import Foundation

enum ClipKind: String, Codable, CaseIterable {
    case web
    case text
    case image
    case video
    case file      // 自定义分类里导入的任意文件（PDF、文档、压缩包等）

    var displayName: String {
        switch self {
        case .web: return "网页"
        case .text: return "文字"
        case .image: return "图片"
        case .video: return "视频"
        case .file: return "文件"
        }
    }

    var symbol: String {
        switch self {
        case .web: return "globe"
        case .text: return "text.alignleft"
        case .image: return "photo.fill"
        case .video: return "play.rectangle.fill"
        case .file: return "doc.fill"
        }
    }

    /// 图片 / 视频：有缩略图、可全屏查看的媒体。
    var isMedia: Bool {
        self == .image || self == .video
    }

    /// 是否把原文件保存在 App 沙盒里（图片、视频，以及自定义分类里的任意文件）。
    var storesFile: Bool {
        self == .image || self == .video || self == .file
    }
}

enum ClipFilter: String, CaseIterable, Identifiable {
    case all
    case web
    case media
    case text

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .web: return "网页"
        case .media: return "视频图片"
        case .text: return "文字"
        }
    }

    func matches(_ kind: ClipKind) -> Bool {
        switch self {
        case .all: return true
        case .web: return kind == .web
        case .media: return kind.isMedia
        case .text: return kind == .text
        }
    }
}
