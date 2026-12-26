import Foundation
import Combine
import LinkPresentation
import UIKit

struct LinkPreviewResult {
    let title: String?
    let imageData: Data?
}

/// 网页预览抓取器。
/// 注意：LPMetadataProvider 必须由这个类实例持有，不能在方法内临时创建后立刻离开作用域，
/// 否则请求会被提前取消。
@MainActor
final class LinkPreviewFetcher: ObservableObject {
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private var provider: LPMetadataProvider?
    private var imageProvider: NSItemProvider?

    func cancel() {
        provider?.cancel()
        provider = nil
        imageProvider = nil
        isLoading = false
    }

    /// 抓取网页标题与预览图。失败时返回 nil 字段，由调用方使用占位图兜底。
    func fetch(from url: URL) async -> LinkPreviewResult {
        cancel()

        let metadataProvider = LPMetadataProvider()
        metadataProvider.timeout = 10
        metadataProvider.shouldFetchSubresources = true
        provider = metadataProvider
        isLoading = true
        errorMessage = nil

        defer {
            if provider === metadataProvider {
                provider = nil
                imageProvider = nil
                isLoading = false
            }
        }

        do {
            let metadata: LPLinkMetadata = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<LPLinkMetadata, Error>) in
                metadataProvider.startFetchingMetadata(for: url) { metadata, error in
                    if let metadata {
                        continuation.resume(returning: metadata)
                    } else {
                        continuation.resume(throwing: error ?? URLError(.cannotParseResponse))
                    }
                }
            }

            var imageData: Data?
            if let imageProvider = metadata.imageProvider {
                self.imageProvider = imageProvider
                if let image = await loadImage(from: imageProvider) {
                    imageData = MediaStore.makeThumbnailData(from: image, maxDimension: 1000, quality: 0.8)
                }
            }

            let title = metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines)
            let usableTitle = (title?.isEmpty == false) ? title : nil
            return LinkPreviewResult(title: usableTitle, imageData: imageData)
        } catch {
            errorMessage = "预览抓取失败，已使用占位图"
            return LinkPreviewResult(title: nil, imageData: nil)
        }
    }

    private func loadImage(from provider: NSItemProvider) async -> UIImage? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                continuation.resume(returning: object as? UIImage)
            }
        }
    }
}
