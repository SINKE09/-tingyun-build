import Foundation
import SwiftData
import Combine
import UIKit

/// 消费分享扩展转交的内容：
/// 1. App Group 队列（首选，扩展写入 UserDefaults + Inbox 目录）；
/// 2. 剪贴板备用通道（没有 App Group 权限时，扩展写入自定义剪贴板类型并唤起本 App）。
/// 扩展本身不碰 SwiftData，所有入库、抓取网页预览、压缩/缩略图都在主 App 里完成。
@MainActor
final class InboxProcessor: ObservableObject {
    static let shared = InboxProcessor()

    @Published private(set) var isProcessing = false

    private let fetcher = LinkPreviewFetcher()

    private init() {}

    // MARK: - App Group 队列

    func processPending(context: ModelContext) async {
        guard !isProcessing else { return }
        let entries = SharedInbox.dequeueAll()
        guard !entries.isEmpty, let inboxDirectory = SharedInbox.inboxDirectory else { return }

        isProcessing = true
        defer { isProcessing = false }
        _ = await processEntries(entries, context: context, mediaDirectory: inboxDirectory, removeSourceFiles: true)
    }

    // MARK: - 剪贴板 / URL 载荷通道

    /// 等正在进行的导入结束，避免新到的分享内容因「忙」被拒绝而丢失。
    private func waitUntilIdle() async {
        var waited = 0
        while isProcessing && waited < 600 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            waited += 1
        }
    }

    /// 读取分享扩展放在剪贴板里的内容并入库，返回给用户看的提示文案。
    func consumeHandoff(context: ModelContext) async -> String {
        await waitUntilIdle()
        guard !isProcessing else {
            return "正在处理其他导入，请稍后再试。"
        }
        let pasteboard = UIPasteboard.general
        guard let data = pasteboard.data(forPasteboardType: SharedInbox.handoffPasteboardType) else {
            return "剪贴板里没有待导入的分享内容。\n请从 Safari 等 App 分享到「停云」后再打开本 App；如果已经分享过，请重试一次分享。"
        }
        guard let payload = SharedInbox.decodeHandoff(data) else {
            pasteboard.items = []
            return "剪贴板里的分享内容已损坏，无法导入。"
        }
        // 读取完成后清空剪贴板，避免下次误导入。
        pasteboard.items = []

        return await handlePayload(payload, context: context)
    }

    /// v1.4：从 `tingyun://import?d=…` 解出的载荷直接入库。
    /// 扩展在发送 URL 前可能也写入了 App Group 队列，这里先清空同一批队列，避免重复添加。
    func consumeImportPayload(_ payload: SharedInbox.HandoffPayload, context: ModelContext) async -> String {
        await waitUntilIdle()
        guard !isProcessing else {
            return "正在处理其他导入，请稍后再试。"
        }
        _ = SharedInbox.dequeueAll()
        return await handlePayload(payload, context: context)
    }

    /// 把载荷（条目 + 内联文件）落到临时目录后交给统一入库流程。
    private func handlePayload(_ payload: SharedInbox.HandoffPayload, context: ModelContext) async -> String {
        isProcessing = true
        defer { isProcessing = false }

        let workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("tingyun-handoff-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        } catch {
            return "无法创建临时目录，导入失败。"
        }
        defer { try? FileManager.default.removeItem(at: workDirectory) }

        var validEntries: [SharedInbox.Entry] = []
        for var entry in payload.entries {
            if entry.kind == "image" || entry.kind == "video" {
                guard let name = SharedInbox.safeFileName(entry.content),
                      let file = payload.files.first(where: { $0.name == name }) else { continue }
                let fileURL = workDirectory.appendingPathComponent(name)
                do {
                    try file.data.write(to: fileURL, options: .atomic)
                } catch {
                    continue
                }
                entry.content = name
            }
            validEntries.append(entry)
        }

        let count = await processEntries(validEntries, context: context, mediaDirectory: workDirectory, removeSourceFiles: true)
        if count > 0 {
            return "已添加 \(count) 条收藏。"
        }
        return "分享的内容为空或格式不受支持，未能导入。请重试一次分享，或在停云里手动添加。"
    }

    // MARK: - 入库

    private func processEntries(
        _ entries: [SharedInbox.Entry],
        context: ModelContext,
        mediaDirectory: URL,
        removeSourceFiles: Bool
    ) async -> Int {
        var added = 0
        let quality = VideoQuality.current

        for entry in entries {
            guard let kind = ClipKind(rawValue: entry.kind) else { continue }

            switch kind {
            case .web:
                guard let url = URLSupport.normalized(entry.content) else { continue }
                let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? "网页链接"
                let placeholderTitle = entry.title.trimmed.isEmpty ? host : entry.title.trimmed
                // 先落盘一条带占位标题的记录，再去抓预览：即使抓取过程中 App 退出，收藏也不会丢。
                let item = ClipItem(
                    kind: ClipKind.web.rawValue,
                    title: placeholderTitle,
                    content: url.absoluteString,
                    previewImageData: nil,
                    linkOriginalURL: url.absoluteString,
                    createdAt: entry.createdAt
                )
                context.insert(item)
                try? context.save()
                added += 1

                let preview = await fetcher.fetch(from: url)
                var changed = false
                if item.titleEditedAt == nil, let title = preview.title?.trimmed, !title.isEmpty, item.title != title {
                    item.title = title
                    changed = true
                }
                if let data = preview.imageData {
                    item.previewImageData = data
                    changed = true
                }
                if changed {
                    try? context.save()
                }

            case .text:
                let body = entry.content.trimmed
                guard !body.isEmpty else { continue }
                let title = entry.title.trimmed.isEmpty ? SharedInbox.autoTitle(for: body) : entry.title.trimmed
                let item = ClipItem(
                    kind: ClipKind.text.rawValue,
                    title: title,
                    content: entry.content,
                    createdAt: entry.createdAt
                )
                context.insert(item)
                try? context.save()
                added += 1

            case .image, .video:
                guard let name = SharedInbox.safeFileName(entry.content) else { continue }
                let fileURL = mediaDirectory.appendingPathComponent(name)
                guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }
                do {
                    let stored: StoredMedia
                    if kind == .video {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try await MediaStore.importVideo(at: fileURL, quality: quality)
                        }.value
                    } else {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try MediaStore.storeImageFile(at: fileURL)
                        }.value
                    }
                    let title = entry.title.trimmed.isEmpty ? kind.displayName : entry.title.trimmed
                    let item = ClipItem(
                        kind: kind.rawValue,
                        title: title,
                        content: stored.relativePath,
                        previewImageData: stored.thumbnailData,
                        createdAt: entry.createdAt
                    )
                    context.insert(item)
                    try? context.save()
                    added += 1
                    if removeSourceFiles { try? FileManager.default.removeItem(at: fileURL) }
                } catch {
                    if removeSourceFiles { try? FileManager.default.removeItem(at: fileURL) }
                    continue
                }

            case .file:
                // 分享扩展只转交网页、文字、图片和视频；任意文件请在 App 的自定义分类里导入。
                continue
            }
        }
        return added
    }
}
