import Foundation
import SwiftData
import Combine

struct ImportResult: Equatable {
    var added: Int = 0
    var skipped: Int = 0
    var failed: Int = 0

    var summary: String {
        "新增 \(added) 条，跳过 \(skipped) 条，失败 \(failed) 条。"
    }
}

enum ImportMode {
    case merge
    case overwrite
}

enum ImportError: LocalizedError {
    case unreadableFile(String)
    case manifestMissing
    case manifestInvalid(String)
    case emptyArchive
    case unsupportedVersion(Int)
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let reason):
            return "无法读取所选文件：\(reason)"
        case .manifestMissing:
            return "归档中缺少 manifest.json，可能不是停云导出的 .tingyun 文件。"
        case .manifestInvalid(let reason):
            return "归档清单无法解析：\(reason)"
        case .emptyArchive:
            return "归档中没有可导入的收藏。"
        case .unsupportedVersion(let version):
            return "归档由更高版本的停云导出（格式版本 \(version)），当前版本无法导入。"
        case .saveFailed(let reason):
            return "写入本地数据库失败：\(reason)"
        }
    }
}

@MainActor
final class ImportService: ObservableObject {
    @Published var isImporting = false
    @Published var progress: Double = 0
    @Published var statusText = ""
    @Published var result: ImportResult?
    @Published var errorMessage: String?

    func clearResult() {
        result = nil
    }

    func clearError() {
        errorMessage = nil
    }

    func startImport(from pickedURL: URL, mode: ImportMode, context: ModelContext) {
        guard !isImporting else { return }
        isImporting = true
        result = nil
        errorMessage = nil
        progress = 0
        statusText = "正在读取归档…"

        Task {
            var copiedURL: URL?
            do {
                let tempURL = try await Self.copyToTemporary(pickedURL: pickedURL)
                copiedURL = tempURL
                let outcome = try await self.performImport(archiveURL: tempURL, mode: mode, context: context)
                if let copiedURL { try? FileManager.default.removeItem(at: copiedURL) }
                self.result = outcome
                self.progress = 1
                self.statusText = "导入完成"
                self.isImporting = false
            } catch {
                if let copiedURL { try? FileManager.default.removeItem(at: copiedURL) }
                self.errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                self.isImporting = false
                self.statusText = ""
            }
        }
    }

    // MARK: - 复制到临时目录（处理安全作用域）

    nonisolated private static func copyToTemporary(pickedURL: URL) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let accessed = pickedURL.startAccessingSecurityScopedResource()
            defer {
                if accessed { pickedURL.stopAccessingSecurityScopedResource() }
            }
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("tingyun-import-\(UUID().uuidString).tingyun")
            try? FileManager.default.removeItem(at: destination)
            do {
                try FileManager.default.copyItem(at: pickedURL, to: destination)
            } catch {
                throw ImportError.unreadableFile(error.localizedDescription)
            }
            return destination
        }.value
    }

    // MARK: - 解包 + 解析清单

    private func performImport(archiveURL: URL, mode: ImportMode, context: ModelContext) async throws -> ImportResult {
        let fm = FileManager.default
        let workDirectory = fm.temporaryDirectory.appendingPathComponent("tingyun-unzip-\(UUID().uuidString)", isDirectory: true)
        let unzippedDirectory = workDirectory.appendingPathComponent("content", isDirectory: true)
        do {
            try fm.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        } catch {
            throw ImportError.unreadableFile("无法创建临时目录")
        }
        defer { try? fm.removeItem(at: workDirectory) }

        let progressHandler: (Double, String) -> Void = { [weak self] value, text in
            Task { @MainActor in
                self?.progress = value
                self?.statusText = text
            }
        }

        progressHandler(0.03, "正在解包归档…")
        let unzipProgress: (Double) -> Void = { value in
            progressHandler(0.03 + value * 0.27, "正在解包归档…")
        }

        let manifest: ExportManifest = try await Task.detached(priority: .userInitiated) {
            _ = try ZipReader.extractAll(from: archiveURL, to: unzippedDirectory, progress: unzipProgress)

            let manifestURL = unzippedDirectory.appendingPathComponent("manifest.json")
            guard fm.fileExists(atPath: manifestURL.path) else {
                throw ImportError.manifestMissing
            }
            let data: Data
            do {
                data = try Data(contentsOf: manifestURL)
            } catch {
                throw ImportError.manifestInvalid("无法读取 manifest.json")
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            do {
                return try decoder.decode(ExportManifest.self, from: data)
            } catch {
                throw ImportError.manifestInvalid(error.localizedDescription)
            }
        }.value

        guard manifest.formatVersion >= 1, manifest.formatVersion <= 3 else {
            throw ImportError.unsupportedVersion(manifest.formatVersion)
        }
        guard !manifest.items.isEmpty else {
            throw ImportError.emptyArchive
        }

        return try await importItems(
            manifest: manifest,
            root: unzippedDirectory,
            mode: mode,
            context: context,
            progress: progressHandler
        )
    }

    // MARK: - 重建收藏

    private func importItems(
        manifest: ExportManifest,
        root: URL,
        mode: ImportMode,
        context: ModelContext,
        progress: @escaping (Double, String) -> Void
    ) async throws -> ImportResult {
        let existingBefore = (try? context.fetch(FetchDescriptor<ClipItem>())) ?? []
        let existingFolders = (try? context.fetch(FetchDescriptor<ClipFolder>())) ?? []
        let existingCategories = (try? context.fetch(FetchDescriptor<CustomCategory>())) ?? []

        if mode == .overwrite {
            for item in existingBefore {
                if item.clipKind.storesFile {
                    MediaStore.remove(relativePath: item.content)
                }
                context.delete(item)
            }
            for folder in existingFolders {
                context.delete(folder)
            }
            for category in existingCategories {
                context.delete(category)
            }
            do {
                try context.save()
            } catch {
                throw ImportError.saveFailed(error.localizedDescription)
            }
        }

        var knownIDs = Set<UUID>()
        if mode == .merge {
            knownIDs = Set(existingBefore.map { $0.id })
        }

        // 先重建文件夹（旧版归档没有 folders 字段，自动跳过）。
        var knownFolderIDs = Set<UUID>()
        if mode == .merge {
            knownFolderIDs = Set(existingFolders.map { $0.id })
        }
        var insertedFolders = false
        for folder in manifest.folders ?? [] {
            guard !knownFolderIDs.contains(folder.id) else { continue }
            let name = folder.name.trimmed
            guard !name.isEmpty, let scope = FolderScope(rawValue: folder.kind) else { continue }
            context.insert(ClipFolder(id: folder.id, name: name, kindRaw: scope.rawValue))
            knownFolderIDs.insert(folder.id)
            insertedFolders = true
        }
        if insertedFolders {
            do {
                try context.save()
            } catch {
                throw ImportError.saveFailed(error.localizedDescription)
            }
        }

        // 再重建自定义大分类（旧版归档没有 categories 字段，自动跳过）。
        var knownCategoryIDs = Set<UUID>()
        if mode == .merge {
            knownCategoryIDs = Set(existingCategories.map { $0.id })
        }
        var insertedCategories = false
        for category in manifest.categories ?? [] {
            guard !knownCategoryIDs.contains(category.id) else { continue }
            let name = category.name.trimmed
            guard !name.isEmpty else { continue }
            let symbol = category.symbol.trimmed.isEmpty ? "tag.fill" : category.symbol
            context.insert(CustomCategory(id: category.id, name: name, symbol: symbol))
            knownCategoryIDs.insert(category.id)
            insertedCategories = true
        }
        if insertedCategories {
            do {
                try context.save()
            } catch {
                throw ImportError.saveFailed(error.localizedDescription)
            }
        }

        var result = ImportResult()
        let total = manifest.items.count
        progress(0.32, "正在导入收藏 0/\(total)…")

        for (index, entry) in manifest.items.enumerated() {
            progress(0.32 + 0.66 * Double(index) / Double(max(total, 1)), "正在导入收藏 \(index + 1)/\(total)…")

            if knownIDs.contains(entry.id) {
                result.skipped += 1
                continue
            }
            guard let kind = ClipKind(rawValue: entry.kind) else {
                result.failed += 1
                continue
            }

            // 缩略图（media/thumbnails/...）
            var previewData: Data?
            if let previewPath = entry.previewImagePath, !previewPath.isEmpty,
               let previewURL = safeURL(relativePath: previewPath, root: root),
               let data = try? Data(contentsOf: previewURL) {
                previewData = data
            }

            // 原文件（media/files/...）：视频、图片，以及自定义分类里的任意文件
            var content = entry.content
            if kind.storesFile {
                guard let mediaPath = entry.mediaPath, !mediaPath.isEmpty,
                      let mediaURL = safeURL(relativePath: mediaPath, root: root),
                      FileManager.default.fileExists(atPath: mediaURL.path) else {
                    result.failed += 1
                    continue
                }
                do {
                    let stored: StoredMedia
                    if kind == .video {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try MediaStore.storeVideoFile(at: mediaURL)
                        }.value
                    } else if kind == .image {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try MediaStore.storeImageFile(at: mediaURL)
                        }.value
                    } else {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try await MediaStore.importGenericFile(at: mediaURL)
                        }.value
                    }
                    content = stored.relativePath
                    if previewData == nil {
                        previewData = stored.thumbnailData
                    }
                } catch {
                    result.failed += 1
                    continue
                }
            }

            var title = entry.title.trimmed
            if title.isEmpty {
                if kind == .web {
                    title = URLSupport.displayHost(for: entry.linkOriginalURL ?? entry.content)
                } else if kind == .text {
                    title = SharedInbox.autoTitle(for: entry.content)
                } else {
                    title = kind.displayName
                }
            }

            let resolvedFolderID: UUID? = entry.folderID.flatMap { knownFolderIDs.contains($0) ? $0 : nil }
            let resolvedCategoryID: UUID? = entry.categoryID.flatMap { knownCategoryIDs.contains($0) ? $0 : nil }
            let item = ClipItem(
                id: entry.id,
                kind: kind.rawValue,
                title: title,
                content: kind.storesFile ? content : entry.content,
                previewImageData: previewData,
                linkOriginalURL: entry.linkOriginalURL,
                createdAt: entry.createdAt,
                isPinned: entry.isPinned,
                note: entry.note,
                folderID: resolvedFolderID,
                sortIndex: entry.sortIndex,
                categoryID: resolvedCategoryID
            )
            context.insert(item)
            do {
                try context.save()
                knownIDs.insert(entry.id)
                result.added += 1
            } catch {
                context.delete(item)
                result.failed += 1
            }
        }

        progress(0.99, "正在收尾…")
        return result
    }

    // MARK: - 路径安全

    private func safeURL(relativePath: String, root: URL) -> URL? {
        let normalized = relativePath.replacingOccurrences(of: "\\", with: "/")
        guard !normalized.hasPrefix("/"), !normalized.contains("\0") else { return nil }
        let parts = normalized.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard !parts.isEmpty else { return nil }
        for part in parts {
            if part == "." || part == ".." || part.contains(":") { return nil }
        }
        var url = root
        for part in parts {
            url.appendPathComponent(part)
        }
        let rootPath = root.standardizedFileURL.path
        let targetPath = url.standardizedFileURL.path
        guard targetPath == rootPath || targetPath.hasPrefix(rootPath + "/") else { return nil }
        return url
    }
}
