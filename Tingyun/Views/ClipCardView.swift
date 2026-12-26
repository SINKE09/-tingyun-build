import SwiftUI
import UIKit

struct ClipCardView: View {
    let item: ClipItem
    var folderName: String? = nil

    @AppStorage(Preferences.webCoverStyleKey) private var webCoverRaw = WebCoverStyle.domain.rawValue

    private var webCoverStyle: WebCoverStyle {
        WebCoverStyle(rawValue: webCoverRaw) ?? .domain
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            thumbnail
                .frame(height: 118)
                .frame(maxWidth: .infinity)
                .clipped()

            VStack(alignment: .leading, spacing: 7) {
                Text(item.title.trimmed.isEmpty ? "未命名" : item.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)

                HStack(spacing: 5) {
                    Image(systemName: item.clipKind.symbol)
                        .font(.system(size: 10, weight: .semibold))
                    Text(RelativeTime.text(for: item.createdAt))
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if folderName != nil {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    if let note = item.note, !note.trimmed.isEmpty {
                        Image(systemName: "text.bubble.fill")
                            .font(.system(size: 10, weight: .semibold))
                    }
                }
                .foregroundStyle(Color.white.opacity(0.62))
            }
            .padding(.horizontal, 11)
            .padding(.top, 9)
            .padding(.bottom, 11)
        }
        .background(Color.white.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassCard(cornerRadius: 16)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 顶部封面

    @ViewBuilder
    private var thumbnail: some View {
        switch item.clipKind {
        case .web:
            webCover
        case .text:
            placeholder
        case .image, .video, .file:
            if let data = item.previewImageData, let image = UIImage(data: data) {
                imageThumbnail(image)
            } else {
                placeholder
            }
        }
    }

    @ViewBuilder
    private var webCover: some View {
        let host = URLSupport.displayHost(for: item.linkOriginalURL ?? item.content)
        if webCoverStyle == .preview,
           let data = item.previewImageData,
           let image = UIImage(data: data) {
            ZStack(alignment: .bottomLeading) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                    .clipped()

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.58)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                domainBadge(host)
                    .padding(8)
            }
        } else {
            DomainCoverView(domain: host)
                .frame(height: 118)
        }
    }

    private func domainBadge(_ host: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "globe")
                .font(.system(size: 9, weight: .semibold))
            Text(host)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.45), in: Capsule())
    }

    private func imageThumbnail(_ image: UIImage) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 118)
                .clipped()
            switch item.clipKind {
            case .video:
                videoBadge
            case .file:
                fileBadge
            default:
                EmptyView()
            }
        }
    }

    private var fileBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "doc.fill")
                .font(.system(size: 9, weight: .bold))
            Text(item.fileExtensionLabel.isEmpty ? "文件" : item.fileExtensionLabel)
                .font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.55), in: Capsule())
        .padding(8)
    }

    private var videoBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "play.fill")
                .font(.system(size: 9, weight: .bold))
            Text("视频")
                .font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.55), in: Capsule())
        .padding(8)
    }

    /// 文字预览 / 媒体占位（图片视频没有缩略图时的兜底）。
    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            switch item.clipKind {
            case .text:
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text(textPreview)
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            case .image, .video:
                VStack(spacing: 8) {
                    Image(systemName: item.clipKind == .video ? "play.rectangle.fill" : "photo.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                    Text(item.clipKind == .video ? "视频" : "图片")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.8))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .web:
                DomainCoverView(domain: URLSupport.displayHost(for: item.linkOriginalURL ?? item.content))

            case .file:
                VStack(spacing: 8) {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                    Text(item.fileExtensionLabel.isEmpty ? "文件" : "文件 · \(item.fileExtensionLabel)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var textPreview: String {
        let cleaned = item.content.replacingOccurrences(of: "\n", with: " ").trimmed
        return cleaned.isEmpty ? "空笔记" : cleaned
    }

    private var gradientColors: [Color] {
        switch item.clipKind {
        case .web:
            return [Color(red: 0.08, green: 0.36, blue: 0.58), Color(red: 0.26, green: 0.16, blue: 0.58)]
        case .text:
            return [Color(red: 0.42, green: 0.26, blue: 0.12), Color(red: 0.24, green: 0.13, blue: 0.38)]
        case .image:
            return [Color(red: 0.06, green: 0.34, blue: 0.32), Color(red: 0.08, green: 0.18, blue: 0.42)]
        case .video:
            return [Color(red: 0.42, green: 0.14, blue: 0.28), Color(red: 0.12, green: 0.13, blue: 0.42)]
        case .file:
            return [Color(red: 0.26, green: 0.22, blue: 0.40), Color(red: 0.10, green: 0.16, blue: 0.32)]
        }
    }
}
