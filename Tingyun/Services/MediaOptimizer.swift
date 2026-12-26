import Foundation
import AVFoundation
import SwiftData
import Combine

/// 把已导入的视频重新压缩（720p），释放存储空间。
/// 只有压缩结果确实更小才替换原文件；任何失败都保留原文件。
@MainActor
final class MediaOptimizer: ObservableObject {
    @Published var isWorking = false
    @Published var statusText = ""
    @Published var summary: String?

    func optimize(videoItems: [ClipItem], context: ModelContext, quality: VideoQuality) {
        guard !isWorking else { return }
        let videos = videoItems.filter { $0.clipKind == .video }
        guard !videos.isEmpty else {
            summary = "还没有视频收藏，无需压缩。"
            return
        }
        let preset = quality.presetName ?? VideoQuality.hd720.presetName ?? AVAssetExportPreset1280x720

        isWorking = true
        summary = nil
        statusText = "准备压缩 \(videos.count) 个视频…"

        Task {
            var done = 0
            var skipped = 0
            var savedBytes: Int64 = 0

            for (index, item) in videos.enumerated() {
                statusText = "正在压缩视频 \(index + 1)/\(videos.count)…"
                let oldPath = item.content
                let oldURL = MediaStore.url(for: oldPath)
                guard FileManager.default.fileExists(atPath: oldURL.path) else {
                    skipped += 1
                    continue
                }
                let oldSize = MediaStore.fileSize(of: oldURL)
                guard oldSize > 0 else {
                    skipped += 1
                    continue
                }

                let compressedURL: URL? = await Task.detached(priority: .utility) {
                    await VideoCompressor.compress(source: oldURL, preset: preset)
                }.value

                guard let compressedURL else {
                    skipped += 1
                    continue
                }
                defer { try? FileManager.default.removeItem(at: compressedURL) }

                let newSize = MediaStore.fileSize(of: compressedURL)
                guard newSize > 0, newSize < oldSize else {
                    skipped += 1
                    continue
                }

                do {
                    let stored: StoredMedia = try await Task.detached(priority: .utility) {
                        try MediaStore.storeVideoFile(at: compressedURL)
                    }.value
                    item.content = stored.relativePath
                    if let thumbnail = stored.thumbnailData {
                        item.previewImageData = thumbnail
                    }
                    try context.save()
                    MediaStore.remove(relativePath: oldPath)
                    savedBytes += (oldSize - newSize)
                    done += 1
                } catch {
                    skipped += 1
                }
            }

            statusText = ""
            isWorking = false
            let savedText = MediaStore.formattedBytes(UInt64(max(savedBytes, 0)))
            if done > 0 {
                summary = "已压缩 \(done) 个视频，节省约 \(savedText)。" + (skipped > 0 ? "\(skipped) 个无需压缩或未能处理，已保留原文件。" : "")
            } else {
                summary = "没有可继续压缩的视频（\(skipped) 个已是较小体积或读取失败）。"
            }
        }
    }
}
