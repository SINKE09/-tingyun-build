import Foundation
import SwiftData

@Model
final class ClipItem {
    var id: UUID
    var kind: String                 // "web" | "text" | "image" | "video"
    var title: String
    var content: String              // 网页：URL；文字：正文；媒体：沙盒相对路径（TingyunMedia/xxx）
    var previewImageData: Data?      // 压缩后的缩略图，离线可看
    var linkOriginalURL: String?
    var createdAt: Date
    var isPinned: Bool
    var note: String?
    var folderID: UUID?              // 可选：所属小文件夹（ClipFolder.id），nil 表示未归类
    var sortIndex: Int?              // 可选：手动拖动排序的位置（越小越靠前），nil 表示按创建时间
    var categoryID: UUID?            // 可选：所属自定义大分类（CustomCategory.id），nil 表示内置分类
    var titleEditedAt: Date?         // 可选：用户手动改过标题的时间；非 nil 时「重新抓取网页预览」不再覆盖标题

    init(
        id: UUID = UUID(),
        kind: String,
        title: String,
        content: String,
        previewImageData: Data? = nil,
        linkOriginalURL: String? = nil,
        createdAt: Date = Date(),
        isPinned: Bool = false,
        note: String? = nil,
        folderID: UUID? = nil,
        sortIndex: Int? = nil,
        categoryID: UUID? = nil,
        titleEditedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.content = content
        self.previewImageData = previewImageData
        self.linkOriginalURL = linkOriginalURL
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.note = note
        self.folderID = folderID
        self.sortIndex = sortIndex
        self.categoryID = categoryID
        self.titleEditedAt = titleEditedAt
    }
}

extension ClipItem {
    var clipKind: ClipKind {
        ClipKind(rawValue: kind) ?? .text
    }
}

/// 自定义大分类：用户自己新建的分类，可以往里放任意内容（网页、文字、图片视频、任意文件）。
@Model
final class CustomCategory {
    var id: UUID
    var name: String
    var symbol: String
    var createdAt: Date

    init(id: UUID = UUID(), name: String, symbol: String = "tag.fill", createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.createdAt = createdAt
    }
}
