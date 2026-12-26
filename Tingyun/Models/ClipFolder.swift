import Foundation
import SwiftData

/// 大分类内的小文件夹。只支持一层，按分类隔离：
/// "web" 属于「网页」、 "text" 属于「文字」、 "media" 属于「视频图片」。
@Model
final class ClipFolder {
    var id: UUID
    var name: String
    var kindRaw: String
    var createdAt: Date

    init(id: UUID = UUID(), name: String, kindRaw: String, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.kindRaw = kindRaw
        self.createdAt = createdAt
    }
}

enum FolderScope: String, CaseIterable, Codable {
    case web
    case text
    case media

    var title: String {
        switch self {
        case .web: return "网页"
        case .text: return "文字"
        case .media: return "视频图片"
        }
    }
}

extension ClipKind {
    /// 这类收藏归属哪个文件夹分类。
    var folderScope: FolderScope {
        switch self {
        case .web: return .web
        case .text: return .text
        case .image, .video, .file: return .media
        }
    }
}

extension ClipFilter {
    /// 「全部」下不显示文件夹，其余分类各自对应一套文件夹。
    var folderScope: FolderScope? {
        switch self {
        case .all: return nil
        case .web: return .web
        case .media: return .media
        case .text: return .text
        }
    }
}
