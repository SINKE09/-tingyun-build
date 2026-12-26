import Foundation
import UIKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import QuickLookThumbnailing

struct StoredMedia {
    let relativePath: String
    let thumbnailData: Data?
}

enum MediaStoreError: LocalizedError {
    case emptyData
    case invalidImage
    case copyFailed
    case missingFile

    var errorDescription: String? {
        switch self {
        case .emptyData: return "媒体内容为空"
        case .invalidImage: return "无法解码这张图片"
        case .copyFailed: return "无法把媒体文件写入 App 沙盒"
        case .missingFile: return "媒体文件不存在"
        }
    }
}

/// 媒体的本地存储。媒体原文件放在 Application Support/TingyunMedia 下，
/// ClipItem.content 只保存相对 Application Support 的路径（TingyunMedia/xxx）。
enum MediaStore {
    static let folderName = "TingyunMedia"

    static var appSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        if !FileManager.default.fileExists(atPath: base.path) {
            try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        }
        return base
    }

    static var mediaDirectory: URL {
        let dir = appSupportDirectory.appendingPathComponent(folderName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func url(for relativePath: String) -> URL {
        if relativePath.hasPrefix("/") {
            return URL(fileURLWithPath: relativePath)
        }
        return appSupportDirectory.appendingPathComponent(relativePath)
    }

    static func fileExists(relativePath: String) -> Bool {
        guard !relativePath.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: url(for: relativePath).path)
    }

    static func remove(relativePath: String) {
        guard !relativePath.isEmpty, !relativePath.hasPrefix("/") else { return }
        let target = url(for: relativePath).standardizedFileURL
        let base = appSupportDirectory.standardizedFileURL.path
        guard target.path.hasPrefix(base + "/") else { return }
        try? FileManager.default.removeItem(at: target)
    }

    // MARK: - 写入

    /// 保存内存中的图片数据（相册选择器返回的 Data）。
    static func storeImageData(_ data: Data) throws -> StoredMedia {
        guard !data.isEmpty else { throw MediaStoreError.emptyData }
        guard let image = UIImage(data: data) else { throw MediaStoreError.invalidImage }
        let ext = imageExtension(for: data) ?? "jpg"
        let fileName = UUID().uuidString.lowercased() + "." + ext
        let relativePath = folderName + "/" + fileName
        let destination = url(for: relativePath)
        try data.write(to: destination, options: .atomic)
        let thumbnail = makeThumbnailData(from: image)
        return StoredMedia(relativePath: relativePath, thumbnailData: thumbnail)
    }

    /// 保存磁盘上的图片文件（文件选择器 / 分享扩展 / 导入归档）。
    static func storeImageFile(at source: URL) throws -> StoredMedia {
        guard FileManager.default.fileExists(atPath: source.path) else { throw MediaStoreError.missingFile }
        guard let image = UIImage(contentsOfFile: source.path) else { throw MediaStoreError.invalidImage }
        let ext = normalizedExtension(source.pathExtension, fallback: "jpg")
        let fileName = UUID().uuidString.lowercased() + "." + ext
        let relativePath = folderName + "/" + fileName
        let destination = url(for: relativePath)
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw MediaStoreError.copyFailed
        }
        let thumbnail = makeThumbnailData(from: image)
        return StoredMedia(relativePath: relativePath, thumbnailData: thumbnail)
    }

    /// 保存视频文件，并截取一帧作为缩略图。
    static func storeVideoFile(at source: URL) throws -> StoredMedia {
        guard FileManager.default.fileExists(atPath: source.path) else { throw MediaStoreError.missingFile }
        let ext = normalizedExtension(source.pathExtension, fallback: "mov")
        let fileName = UUID().uuidString.lowercased() + "." + ext
        let relativePath = folderName + "/" + fileName
        let destination = url(for: relativePath)
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw MediaStoreError.copyFailed
        }
        let thumbnail = makeVideoThumbnailData(for: destination)
        return StoredMedia(relativePath: relativePath, thumbnailData: thumbnail)
    }

    /// 保存任意类型的文件（自定义分类里导入的 PDF、文档、压缩包、音频等）。
    /// 原文件原样保存到 TingyunMedia，并尝试用 QuickLook 生成缩略图；生成失败时返回 nil 缩略图。
    static func importGenericFile(at source: URL) async throws -> StoredMedia {
        guard FileManager.default.fileExists(atPath: source.path) else { throw MediaStoreError.missingFile }
        let ext = normalizedExtension(source.pathExtension, fallback: "dat")
        let fileName = UUID().uuidString.lowercased() + "." + ext
        let relativePath = folderName + "/" + fileName
        let destination = url(for: relativePath)
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw MediaStoreError.copyFailed
        }
        let thumbnail = await makeQuickLookThumbnail(for: destination)
        return StoredMedia(relativePath: relativePath, thumbnailData: thumbnail)
    }

    /// 导入视频的统一入口：按设置做 HEVC 压缩；压缩失败或体积没变小就回退保存原文件。
    static func importVideo(at source: URL, quality: VideoQuality) async throws -> StoredMedia {
        guard FileManager.default.fileExists(atPath: source.path) else { throw MediaStoreError.missingFile }
        guard let preset = quality.presetName else {
            return try storeVideoFile(at: source)
        }
        let originalSize = fileSize(of: source)
        guard let compressedURL = await VideoCompressor.compress(source: source, preset: preset) else {
            return try storeVideoFile(at: source)
        }
        defer { try? FileManager.default.removeItem(at: compressedURL) }
        let compressedSize = fileSize(of: compressedURL)
        if compressedSize > 0, originalSize == 0 || compressedSize < originalSize {
            if let stored = try? storeVideoFile(at: compressedURL) {
                return stored
            }
        }
        return try storeVideoFile(at: source)
    }

    static func fileSize(of url: URL) -> Int64 {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let number = attributes[.size] as? NSNumber else { return 0 }
        return number.int64Value
    }

    // MARK: - 缩略图

    static func makeThumbnailData(from image: UIImage, maxDimension: CGFloat = 1000, quality: CGFloat = 0.78) -> Data? {
        let sourceSize = image.size
        guard sourceSize.width > 0, sourceSize.height > 0 else { return nil }
        let ratio = min(1, maxDimension / max(sourceSize.width, sourceSize.height))
        let target = CGSize(
            width: max(1, (sourceSize.width * ratio).rounded()),
            height: max(1, (sourceSize.height * ratio).rounded())
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let redrawn = renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(red: 0.06, green: 0.075, blue: 0.13, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return redrawn.jpegData(compressionQuality: quality)
    }

    /// 用系统 QuickLook 生成文档类文件的缩略图（PDF、演示文稿、表格、文本等）。
    static func makeQuickLookThumbnail(for url: URL) async -> Data? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: 640, height: 640),
            scale: 1,
            representationTypes: .thumbnail
        )
        guard let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else {
            return nil
        }
        return makeThumbnailData(from: representation.uiImage, maxDimension: 1000, quality: 0.78)
    }

    static func makeVideoThumbnailData(for url: URL) -> Data? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1000, height: 1000)
        let time = CMTime(seconds: 0.4, preferredTimescale: 600)
        if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
            return makeThumbnailData(from: UIImage(cgImage: cgImage))
        }
        if let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) {
            return makeThumbnailData(from: UIImage(cgImage: cgImage))
        }
        return nil
    }

    static func totalBytes() -> UInt64 {
        let directory = mediaDirectory
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: UInt64 = 0
        for case let url as URL in enumerator {
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += UInt64(size)
            }
        }
        return total
    }

    static func formattedBytes(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        return formatter.string(fromByteCount: Int64(bytes))
    }

    // MARK: - 工具

    private static func imageExtension(for data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let uti = CGImageSourceGetType(source) else {
            return nil
        }
        let type = UTType(uti as String)
        return type?.preferredFilenameExtension
    }

    private static func normalizedExtension(_ ext: String, fallback: String) -> String {
        let clean = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        return clean.isEmpty ? fallback : clean
    }
}
