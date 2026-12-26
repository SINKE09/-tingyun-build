import Foundation
import AVFoundation

/// 用 AVAssetExportSession 对视频做 HEVC 重编码，输出到临时目录。
/// 失败、被取消或输出为空时返回 nil，调用方应回退到原文件，绝不能丢数据。
enum VideoCompressor {
    static func compress(source: URL, preset: String) async -> URL? {
        guard FileManager.default.fileExists(atPath: source.path) else { return nil }
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { return nil }

        let useMP4 = session.supportedFileTypes.contains(.mp4)
        let fileType: AVFileType = useMP4 ? .mp4 : .mov
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("tingyun-video-\(UUID().uuidString)")
        let outputURL = base.appendingPathExtension(useMP4 ? "mp4" : "mov")
        try? FileManager.default.removeItem(at: outputURL)

        session.outputURL = outputURL
        session.outputFileType = fileType
        session.shouldOptimizeForNetworkUse = true

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously {
                continuation.resume()
            }
        }

        guard session.status == .completed else {
            session.cancelExport()
            try? FileManager.default.removeItem(at: outputURL)
            return nil
        }
        guard let size = try? FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? NSNumber,
              size.int64Value > 0 else {
            try? FileManager.default.removeItem(at: outputURL)
            return nil
        }
        return outputURL
    }
}
