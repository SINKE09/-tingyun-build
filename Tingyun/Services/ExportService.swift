import Foundation
import SwiftData
import Combine

struct ExportManifest: Codable {
    var formatVersion: Int
    var app: String
    var exportedAt: Date
    var items: [ExportItem]
    var folders: [ExportFolder]?       // 格式版本 2 起包含；旧归档没有这个字段也能导入
    var categories: [ExportCategory]?  // 格式版本 3 起包含：自定义大分类
}

/// 小文件夹（按分类隔离）。
struct ExportFolder: Codable {
    var id: UUID
    var name: String
    var kind: String               // "web" | "text" | "media"
}

/// 自定义大分类。
struct ExportCategory: Codable {
    var id: UUID
    var name: String
    var symbol: String
}

struct ExportItem: Codable {
    var id: UUID
    var kind: String
    var title: String
    var content: String
    var linkOriginalURL: String?
    var createdAt: Date
    var isPinned: Bool
    var note: String?
    var previewImagePath: String?   // media/thumbnails/<uuid>.jpg
    var mediaPath: String?          // media/files/<uuid>.<ext>
    var folderID: UUID?             // 所属小文件夹；nil 表示未归类
    var sortIndex: Int?             // 手动排序位置（格式版本 3 起）
    var categoryID: UUID?           // 所属自定义分类（格式版本 3 起）
}

private struct ExportSnapshot {
    let id: UUID
    let kind: String
    let title: String
    let content: String
    let linkOriginalURL: String?
    let createdAt: Date
    let isPinned: Bool
    let note: String?
    let previewImageData: Data?
    let mediaFileURL: URL?
    let mediaFileExtension: String
    let folderID: UUID?
    let sortIndex: Int?
    let categoryID: UUID?
}

enum ExportError: LocalizedError {
    case manifestFailed

    var errorDescription: String? {
        switch self {
        case .manifestFailed: return "生成归档清单失败"
        }
    }
}

/// 把所有收藏打包成 .tingyun（本质是 zip：manifest.json + media/）。
/// 导出在后台线程完成，通过 progress / statusText 回报进度。
@MainActor
final class ExportService: ObservableObject {
    @Published var isExporting = false
    @Published var progress: Double = 0
    @Published var statusText = ""
    @Published var exportedFileURL: URL?
    @Published var errorMessage: String?

    func clearState() {
        errorMessage = nil
        exportedFileURL = nil
    }

    func export(items: [ClipItem], folders: [ClipFolder] = [], categories: [CustomCategory] = []) {
        guard !isExporting else { return }
        guard !items.isEmpty else {
            errorMessage = "还没有可导出的收藏。"
            return
        }

        errorMessage = nil
        exportedFileURL = nil
        isExporting = true
        progress = 0
        statusText = "正在准备导出…"

        let folderSnapshots = folders
            .sorted { $0.createdAt < $1.createdAt }
            .map { ExportFolder(id: $0.id, name: $0.name, kind: $0.kindRaw) }
        let categorySnapshots = categories
            .sorted { $0.createdAt < $1.createdAt }
            .map { ExportCategory(id: $0.id, name: $0.name, symbol: $0.symbol) }

        let snapshots: [ExportSnapshot] = items.map { item in
            let kind = item.clipKind
            var mediaURL: URL?
            if kind.storesFile, !item.content.isEmpty {
                let candidate = MediaStore.url(for: item.content)
                if FileManager.default.fileExists(atPath: candidate.path) {
                    mediaURL = candidate
                }
            }
            let rawExt = (item.content as NSString).pathExtension
            let fallbackExt: String
            switch kind {
            case .video: fallbackExt = "mov"
            case .file: fallbackExt = "dat"
            default: fallbackExt = "jpg"
            }
            return ExportSnapshot(
                id: item.id,
                kind: item.kind,
                title: item.title,
                content: item.content,
                linkOriginalURL: item.linkOriginalURL,
                createdAt: item.createdAt,
                isPinned: item.isPinned,
                note: item.note,
                previewImageData: item.previewImageData,
                mediaFileURL: mediaURL,
                mediaFileExtension: rawExt.isEmpty ? fallbackExt : rawExt,
                folderID: item.folderID,
                sortIndex: item.sortIndex,
                categoryID: item.categoryID
            )
        }

        let progressHandler: (Double, String) -> Void = { [weak self] value, text in
            Task { @MainActor in
                self?.progress = value
                self?.statusText = text
            }
        }

        Task {
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    try Self.performExport(snapshots: snapshots, folders: folderSnapshots, categories: categorySnapshots, progress: progressHandler)
                }.value
                self.exportedFileURL = url
                self.progress = 1
                self.statusText = "导出完成"
                self.isExporting = false
            } catch {
                self.errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                self.isExporting = false
                self.statusText = ""
            }
        }
    }

    // MARK: - 后台打包

    nonisolated private static func performExport(snapshots: [ExportSnapshot], folders: [ExportFolder], categories: [ExportCategory], progress: @escaping (Double, String) -> Void) throws -> URL {
        let fm = FileManager.default
        let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        let exportDirectory = documents.appendingPathComponent("Exports", isDirectory: true)
        do {
            try fm.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        } catch {
            throw ZipError.cannotCreateArchive
        }

        let nameFormatter = DateFormatter()
        nameFormatter.locale = Locale(identifier: "en_US_POSIX")
        nameFormatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = nameFormatter.string(from: Date())
        let suffix = UUID().uuidString.prefix(4).lowercased()
        let outputURL = exportDirectory.appendingPathComponent("Tingyun-\(stamp)-\(suffix).tingyun")

        progress(0.03, "正在整理收藏…")

        var entries: [ZipEntry] = []
        var manifestItems: [ExportItem] = []
        let total = max(snapshots.count, 1)

        for (index, snapshot) in snapshots.enumerated() {
            var previewPath: String?
            if let data = snapshot.previewImageData, !data.isEmpty {
                let path = "media/thumbnails/\(snapshot.id.uuidString).jpg"
                entries.append(ZipEntry(path: path, data: data))
                previewPath = path
            }

            var mediaPath: String?
            if let mediaURL = snapshot.mediaFileURL {
                let ext = sanitizeExtension(snapshot.mediaFileExtension)
                let path = "media/files/\(snapshot.id.uuidString).\(ext)"
                entries.append(ZipEntry(path: path, fileURL: mediaURL))
                mediaPath = path
            }

            manifestItems.append(ExportItem(
                id: snapshot.id,
                kind: snapshot.kind,
                title: snapshot.title,
                content: snapshot.content,
                linkOriginalURL: snapshot.linkOriginalURL,
                createdAt: snapshot.createdAt,
                isPinned: snapshot.isPinned,
                note: snapshot.note,
                previewImagePath: previewPath,
                mediaPath: mediaPath,
                folderID: snapshot.folderID,
                sortIndex: snapshot.sortIndex,
                categoryID: snapshot.categoryID
            ))

            let fraction = 0.05 + 0.60 * Double(index + 1) / Double(total)
            progress(min(fraction, 0.66), "正在整理媒体 \(index + 1)/\(snapshots.count)…")
        }

        let manifest = ExportManifest(
            formatVersion: 3,
            app: "Tingyun",
            exportedAt: Date(),
            items: manifestItems,
            folders: folders.isEmpty ? nil : folders,
            categories: categories.isEmpty ? nil : categories
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let manifestData: Data
        do {
            manifestData = try encoder.encode(manifest)
        } catch {
            throw ExportError.manifestFailed
        }
        entries.insert(ZipEntry(path: "manifest.json", data: manifestData), at: 0)

        progress(0.68, "正在打包归档…")
        try ZipWriter.write(entries: entries, to: outputURL)
        progress(0.96, "正在清理旧归档…")
        pruneOldExports(in: exportDirectory, keeping: 5, current: outputURL)
        progress(1.0, "导出完成")
        return outputURL
    }

    nonisolated private static func sanitizeExtension(_ ext: String) -> String {
        let clean = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        return clean.isEmpty ? "bin" : clean
    }

    nonisolated private static func pruneOldExports(in directory: URL, keeping limit: Int, current: URL) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let archives = urls.filter { $0.pathExtension.lowercased() == "tingyun" }
        let sorted = archives.sorted { lhs, rhs in
            let left = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let right = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return left > right
        }
        for (index, url) in sorted.enumerated() where index >= limit {
            if url.standardizedFileURL != current.standardizedFileURL {
                try? fm.removeItem(at: url)
            }
        }
    }
}
