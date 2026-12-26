import SwiftUI
import UIKit

/// 列表显示模式（简洁）与整理模式共用的一行：左侧小封面 / 缩略图，中间标题 + 副标题（网页为网址）。
struct ClipListRow: View {
    let item: ClipItem
    var showsChevron: Bool = true

    @AppStorage(Preferences.webCoverStyleKey) private var webCoverRaw = WebCoverStyle.domain.rawValue

    private var webCoverStyle: WebCoverStyle {
        WebCoverStyle(rawValue: webCoverRaw) ?? .domain
    }

    var body: some View {
        HStack(spacing: 11) {
            ClipRowThumbnail(item: item, style: webCoverStyle)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.38))
                    }
                    Text(item.title.trimmed.isEmpty ? "未命名" : item.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Text(item.listSubtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Text(RelativeTime.text(for: item.createdAt))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.42))
                .lineLimit(1)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.25))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassCard(cornerRadius: 16)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// 整理模式（拖动排序 / 多选）的一行。
struct ClipEditRow: View {
    let item: ClipItem

    var body: some View {
        HStack(spacing: 10) {
            ClipRowThumbnail(item: item, style: WebCoverStyle.current, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.38))
                    }
                    Text(item.title.trimmed.isEmpty ? "未命名" : item.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Text(item.listSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 小尺寸封面 / 缩略图（列表与整理行共用）。
/// v1.4 重写：每种类型都显式按 `size × size` 排版后统一裁剪，
/// 网页使用专门为小尺寸设计的 MiniCoverView，不再把 118pt 高的大封面塞进小方框裁切。
struct ClipRowThumbnail: View {
    let item: ClipItem
    let style: WebCoverStyle
    var size: CGFloat = 46

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
    }

    var body: some View {
        ZStack {
            switch item.clipKind {
            case .web:
                webThumb
            case .image, .video:
                mediaThumb
            case .text:
                placeholder(symbol: "text.alignleft")
            case .file:
                fileThumb
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6))
    }

    // MARK: 网页

    @ViewBuilder
    private var webThumb: some View {
        let host = URLSupport.displayHost(for: item.linkOriginalURL ?? item.content)
        if style == .preview, let image = decodedPreview {
            filled(image)
        } else {
            MiniCoverView(domain: host, size: size)
        }
    }

    // MARK: 图片 / 视频

    @ViewBuilder
    private var mediaThumb: some View {
        ZStack {
            if let image = decodedPreview {
                filled(image)
            } else {
                placeholder(symbol: item.clipKind.symbol)
            }
            if item.clipKind == .video {
                Image(systemName: "play.fill")
                    .font(.system(size: size * 0.2, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: size * 0.42, height: size * 0.42)
                    .background(Color.black.opacity(0.45), in: Circle())
            }
        }
        .frame(width: size, height: size)
    }

    // MARK: 任意文件

    @ViewBuilder
    private var fileThumb: some View {
        if let image = decodedPreview {
            filled(image)
        } else {
            ZStack {
                gradient
                VStack(spacing: 1) {
                    Image(systemName: "doc.fill")
                        .font(.system(size: size * 0.3, weight: .semibold))
                    if !item.fileExtensionLabel.isEmpty {
                        Text(item.fileExtensionLabel)
                            .font(.system(size: size * 0.18, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 2)
            }
            .frame(width: size, height: size)
        }
    }

    // MARK: 共用部件

    private var decodedPreview: UIImage? {
        guard let data = item.previewImageData else { return nil }
        return UIImage(data: data)
    }

    /// 等比填充并按尺寸居中裁剪。
    private func filled(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipped()
    }

    private func placeholder(symbol: String) -> some View {
        ZStack {
            gradient
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .frame(width: size, height: size)
    }

    private var gradient: some View {
        LinearGradient(colors: item.rowGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// 专为列表小尺寸设计的站点封面：域名取色渐变底 + 圆形字母标。
/// 所有元素尺寸都按 `size` 等比计算，不会出现大封面被小窗口裁掉的问题。
struct MiniCoverView: View {
    let domain: String
    let size: CGFloat

    var body: some View {
        let style = DomainStyle(domain: domain)
        ZStack {
            LinearGradient(
                colors: [style.top, style.bottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(style.accent.opacity(0.36))
                .frame(width: size * 0.78, height: size * 0.78)
                .blur(radius: size * 0.2)
                .offset(x: size * 0.3, y: -size * 0.28)

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.16))
                Circle()
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: max(0.6, size * 0.014))
                Text(style.letter)
                    .font(.system(size: size * 0.3, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(width: size * 0.58, height: size * 0.58)
        }
        .frame(width: size, height: size)
        .clipped()
    }
}

extension ClipItem {
    /// 列表里标题下方的副标题：网页显示网址（去掉协议头），文字显示首行，媒体/文件显示类型。
    var listSubtitle: String {
        switch clipKind {
        case .web:
            var text = (linkOriginalURL ?? content).trimmed
            for prefix in ["https://", "http://"] {
                if text.lowercased().hasPrefix(prefix) {
                    text = String(text.dropFirst(prefix.count))
                    break
                }
            }
            if text.hasSuffix("/") { text.removeLast() }
            return text.isEmpty ? "网页链接" : text
        case .text:
            let cleaned = content.replacingOccurrences(of: "\n", with: " ").trimmed
            return cleaned.isEmpty ? "空笔记" : cleaned
        case .image:
            return "图片"
        case .video:
            return "视频"
        case .file:
            let ext = fileExtensionLabel
            return ext.isEmpty ? "文件" : "文件 · \(ext)"
        }
    }

    /// 文件名 / 媒体路径里的扩展名（大写）；没有时返回空字符串。
    var fileExtensionLabel: String {
        let source = clipKind == .file ? title : content
        let ext = (source as NSString).pathExtension.uppercased()
        return ext.count > 5 ? String(ext.prefix(4)) : ext
    }

    /// 列表小缩略图在无图时的渐变配色。
    var rowGradientColors: [Color] {
        switch clipKind {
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
