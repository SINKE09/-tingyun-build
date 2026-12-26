import UIKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 扩展界面（只做状态提示，不承载业务）

struct ShareStatusView: View {
    let title: String
    let detail: String
    let isError: Bool
    let primaryTitle: String?
    let onPrimary: (() -> Void)?
    let onDone: (() -> Void)?

    private let accent = Color(red: 0.20, green: 0.72, blue: 0.98)

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill((isError ? Color.orange : accent).opacity(0.16))
                    .frame(width: 78, height: 78)
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(isError ? Color.orange : accent)
            }

            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Color.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            buttons
                .padding(.top, 4)
        }
        .padding(26)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.045, green: 0.06, blue: 0.12).ignoresSafeArea())
    }

    @ViewBuilder
    private var buttons: some View {
        if let primaryTitle, let onPrimary {
            Button(primaryTitle, action: onPrimary)
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.15, green: 0.62, blue: 0.9))
                .controlSize(.large)
            if let onDone {
                Button("完成", action: onDone)
                    .buttonStyle(.bordered)
                    .tint(Color.white.opacity(0.75))
            }
        } else if let onDone {
            Button("完成", action: onDone)
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.15, green: 0.62, blue: 0.9))
                .controlSize(.large)
        }
    }
}

// MARK: - Share Extension 入口

final class ShareViewController: UIViewController {
    private var hosting: UIHostingController<ShareStatusView>?
    private var finished = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.045, green: 0.06, blue: 0.12, alpha: 1)
        show(title: "正在保存到停云…", detail: "", isError: false, showDone: false)
        Task { await handleShare() }
    }

    private func show(
        title: String,
        detail: String,
        isError: Bool,
        primaryTitle: String? = nil,
        onPrimary: (() -> Void)? = nil,
        showDone: Bool
    ) {
        let done: (() -> Void)? = showDone ? { [weak self] in self?.finish() } : nil
        let root = ShareStatusView(
            title: title,
            detail: detail,
            isError: isError,
            primaryTitle: primaryTitle,
            onPrimary: onPrimary,
            onDone: done
        )
        if let hosting {
            hosting.rootView = root
        } else {
            let controller = UIHostingController(rootView: root)
            controller.view.backgroundColor = .clear
            addChild(controller)
            controller.view.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(controller.view)
            NSLayoutConstraint.activate([
                controller.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                controller.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                controller.view.topAnchor.constraint(equalTo: view.topAnchor),
                controller.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
            controller.didMove(toParent: self)
            hosting = controller
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    // MARK: 处理分享内容

    private struct ParseOutcome {
        var entries: [SharedInbox.Entry] = []
        var failed = false
    }

    /// 交给主 App 的载荷（剪贴板 / URL 通道使用）。
    private struct Handoff {
        var payloadData: Data?
        var dropped: Int
    }

    private func handleShare() async {
        guard let inputItems = extensionContext?.inputItems as? [NSExtensionItem], !inputItems.isEmpty else {
            show(title: "没有可保存的内容", detail: "", isError: true, showDone: true)
            return
        }

        var allEntries: [SharedInbox.Entry] = []
        var failedCount = 0
        for item in inputItems {
            let outcome = await parse(item)
            allEntries.append(contentsOf: outcome.entries)
            if outcome.failed { failedCount += 1 }
        }

        guard !allEntries.isEmpty else {
            show(
                title: "无法读取分享内容",
                detail: "请重试一次分享；如果仍然不行，可以复制链接后回到停云手动添加。",
                isError: true,
                showDone: true
            )
            return
        }

        // 通道一：App Group 共享队列（签名包含 App Group 时可用）。
        var enqueued = false
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedInbox.appGroupID) != nil,
           SharedInbox.enqueue(allEntries) {
            enqueued = true
        }
        let handoff = buildHandoff(entries: allEntries)

        // 通道二：URL 内嵌载荷（首选，不依赖任何权限，也不触碰剪贴板）。
        // 即使已经写入 App Group 也优先走这条路：主 App 读取 URL 载荷时会清掉同一批队列，不会重复入库；
        // 即使主 App 因签名原因读不到 App Group，也能从 URL 里拿到完整内容。
        if let payloadData = handoff.payloadData,
           let payload = SharedInbox.decodeHandoff(payloadData),
           let url = SharedInbox.makeImportURL(payload: payload) {
            let opened = openContainingApp(url)
            var detail = "内容已备好，共 \(allEntries.count) 条。"
            if handoff.dropped + failedCount > 0 {
                detail += "另有 \(handoff.dropped + failedCount) 项体积过大或读取失败，未包含在内。"
            }
            detail += opened
                ? "\n停云没有自动打开的话，点下方按钮继续。"
                : "\n请点下方按钮，在停云里完成保存。"
            show(
                title: "转交到停云",
                detail: detail,
                isError: false,
                primaryTitle: "打开停云保存",
                onPrimary: { [weak self] in self?.openContainingApp(url) },
                showDone: true
            )
            return
        }

        // 通道三：内容较大、无法塞进 URL。已写入 App Group 时直接提示成功并唤醒停云。
        if enqueued {
            _ = openContainingApp(SharedInbox.inboxURL ?? SharedInbox.handoffURL)
            var detail = "共 \(allEntries.count) 条，回到停云即可查看。"
            if failedCount > 0 {
                detail += "\n另有 \(failedCount) 项读取失败。"
            }
            show(title: "已保存到停云", detail: detail, isError: false, showDone: true)
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            finish()
            return
        }

        // 通道四：既没有 App Group，内容又太大 → 剪贴板 + 唤起主 App 读取。
        await handoffViaPasteboard(handoff: handoff, entryCount: allEntries.count, failedCount: failedCount)
    }

    /// 组装载荷：条目 + 体积允许范围内的媒体文件数据。
    private func buildHandoff(entries: [SharedInbox.Entry]) -> Handoff {
        var accepted: [SharedInbox.Entry] = []
        var files: [SharedInbox.HandoffFile] = []
        var dropped = 0
        var totalBytes = 0

        for entry in entries {
            let isMedia = entry.kind == "image" || entry.kind == "video"
            guard isMedia else {
                accepted.append(entry)
                continue
            }
            guard let safeName = SharedInbox.safeFileName(entry.content),
                  let url = SharedInbox.mediaURL(fileName: safeName),
                  let data = try? Data(contentsOf: url), !data.isEmpty else {
                dropped += 1
                continue
            }
            guard data.count <= SharedInbox.handoffPerFileLimit,
                  totalBytes + data.count <= SharedInbox.handoffTotalLimit else {
                dropped += 1
                continue
            }
            totalBytes += data.count
            files.append(SharedInbox.HandoffFile(name: safeName, data: data))
            var adjusted = entry
            adjusted.content = safeName
            accepted.append(adjusted)
        }

        let payload = SharedInbox.HandoffPayload(entries: accepted, files: files)
        return Handoff(
            payloadData: SharedInbox.encodeHandoff(payload: payload),
            dropped: dropped
        )
    }

    /// 备用：把分享内容写入自定义剪贴板类型并尝试唤起主 App（tingyun://handoff）。
    private func handoffViaPasteboard(handoff: Handoff, entryCount: Int, failedCount: Int) async {
        guard let payloadData = handoff.payloadData else {
            show(
                title: "分享内容过大，无法转交",
                detail: "请回到停云，在对应分类里直接添加。",
                isError: true,
                showDone: true
            )
            return
        }

        UIPasteboard.general.setData(payloadData, forPasteboardType: SharedInbox.handoffPasteboardType)
        let url = SharedInbox.handoffURL
        let opened = openContainingApp(url)

        var lines: [String] = []
        lines.append("共 \(entryCount - handoff.dropped) 条已放入剪贴板。")
        if handoff.dropped + failedCount > 0 {
            lines.append("另有 \(handoff.dropped + failedCount) 项未能转交（媒体过大或读取失败），可在停云里手动添加。")
        }
        if opened {
            lines.append("正在打开停云，如出现「允许粘贴」请点允许；没自动打开就点下方按钮。")
        } else {
            lines.append("请打开停云 →「设置」→「备份导出与导入」→「从剪贴板导入分享内容」。")
        }
        show(
            title: "转交到停云",
            detail: lines.joined(separator: "\n"),
            isError: false,
            primaryTitle: "打开停云完成导入",
            onPrimary: { [weak self] in self?.openContainingApp(url) },
            showDone: true
        )
    }

    /// 沿响应链找到宿主 UIApplication 并打开 tingyun:// URL。
    /// 扩展里不能直接引用 UIApplication.shared，只能用响应链拿到实例再调用 open。
    @discardableResult
    private func openContainingApp(_ url: URL?) -> Bool {
        guard let url else { return false }
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return true
            }
            responder = current.next
        }
        return false
    }

    // MARK: - 解析分享内容

    private func parse(_ item: NSExtensionItem) async -> ParseOutcome {
        let providers = item.attachments ?? []
        var outcome = ParseOutcome()

        // 1. 网页链接（Safari 及其他浏览器）
        if let urlProvider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.url.identifier) }) {
            if let url = await loadURL(from: urlProvider) {
                outcome.entries.append(webEntry(for: url))
                return outcome
            }
        }

        // 2. 图片 / 视频（相册、文件等）
        var handledMedia = false
        for provider in providers {
            guard let typeIdentifier = mediaTypeIdentifier(for: provider) else { continue }
            handledMedia = true
            let isVideo = isMovieType(typeIdentifier)
            if let fileName = await copyMedia(from: provider, typeIdentifier: typeIdentifier, isVideo: isVideo) {
                outcome.entries.append(SharedInbox.Entry(
                    kind: isVideo ? "video" : "image",
                    title: isVideo ? "分享的视频" : "分享的图片",
                    content: fileName
                ))
            } else {
                outcome.failed = true
            }
        }
        if handledMedia { return outcome }

        // 3. 部分浏览器 / App 只提供纯文本：先看文本里是否包含 http(s) 链接
        let attachedText = item.attributedContentText?.string
        if let text = attachedText, let url = SharedInbox.firstWebURL(in: text) {
            outcome.entries.append(webEntry(for: url))
            return outcome
        }
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            if let text = await loadText(from: provider) {
                if let url = SharedInbox.firstWebURL(in: text) {
                    outcome.entries.append(webEntry(for: url))
                    return outcome
                }
                if let trimmed = text.trimmedNonEmpty {
                    outcome.entries.append(SharedInbox.Entry(kind: "text", title: SharedInbox.autoTitle(for: trimmed), content: trimmed))
                    return outcome
                }
            }
        }

        // 4. 备忘录等只给 attributedContentText 的纯文字
        if let text = attachedText?.trimmedNonEmpty {
            outcome.entries.append(SharedInbox.Entry(kind: "text", title: SharedInbox.autoTitle(for: text), content: text))
            return outcome
        }

        outcome.failed = true
        return outcome
    }

    private func webEntry(for url: URL) -> SharedInbox.Entry {
        let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? "网页链接"
        return SharedInbox.Entry(kind: "web", title: host, content: url.absoluteString)
    }

    private func mediaTypeIdentifier(for provider: NSItemProvider) -> String? {
        for identifier in provider.registeredTypeIdentifiers {
            guard let type = UTType(identifier) else { continue }
            if type.conforms(to: .movie) || type.conforms(to: .video) || type.conforms(to: .image) {
                return identifier
            }
        }
        return nil
    }

    private func isMovieType(_ identifier: String) -> Bool {
        guard let type = UTType(identifier) else { return false }
        return type.conforms(to: .movie) || type.conforms(to: .video)
    }

    /// 只允许回调一次，避免「系统回调」与「超时兜底」同时 resume 造成崩溃。
    private final class OnceFlag {
        private let lock = NSLock()
        private var done = false
        func claim() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if done { return false }
            done = true
            return true
        }
    }

    private func loadItemWithTimeout(from provider: NSItemProvider, typeIdentifier: String, seconds: Double = 6) async -> NSSecureCoding? {
        await withCheckedContinuation { (continuation: CheckedContinuation<NSSecureCoding?, Never>) in
            let flag = OnceFlag()
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { value, _ in
                if flag.claim() { continuation.resume(returning: value) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) {
                if flag.claim() { continuation.resume(returning: nil) }
            }
        }
    }

    private func loadURL(from provider: NSItemProvider) async -> URL? {
        let identifier = provider.registeredTypeIdentifiers.first {
            UTType($0)?.conforms(to: .url) == true
        } ?? UTType.url.identifier
        let item = await loadItemWithTimeout(from: provider, typeIdentifier: identifier)
        if let nsURL = item as? NSURL { return nsURL as URL }
        if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) { return url }
        if let nsString = item as? NSString {
            let text = nsString as String
            if let url = URL(string: text.trimmed) { return url }
            return SharedInbox.firstWebURL(in: text)
        }
        return nil
    }

    private func loadText(from provider: NSItemProvider) async -> String? {
        let item = await loadItemWithTimeout(from: provider, typeIdentifier: UTType.plainText.identifier)
        if let nsString = item as? NSString { return nsString as String }
        if let data = item as? Data { return String(data: data, encoding: .utf8) }
        return nil
    }

    private func copyMedia(from provider: NSItemProvider, typeIdentifier: String, isVideo: Bool) async -> String? {
        guard let inbox = SharedInbox.inboxDirectory else { return nil }

        let copiedName: String? = await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            let flag = OnceFlag()
            provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
                guard flag.claim() else { return }
                guard let url else {
                    continuation.resume(returning: nil)
                    return
                }
                let originalExt = url.pathExtension
                let preferredExt = UTType(typeIdentifier)?.preferredFilenameExtension
                let ext = originalExt.isEmpty ? (preferredExt ?? (isVideo ? "mov" : "jpg")) : originalExt
                let name = SharedInbox.makeMediaFileName(extension: ext)
                let destination = inbox.appendingPathComponent(name)
                do {
                    try? FileManager.default.removeItem(at: destination)
                    try FileManager.default.copyItem(at: url, to: destination)
                    continuation.resume(returning: name)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20) {
                if flag.claim() { continuation.resume(returning: nil) }
            }
        }
        if let copiedName { return copiedName }

        // 某些来源只提供 Data 表示，图片走一次数据兜底。
        guard !isVideo else { return nil }
        return await copyMediaData(from: provider, typeIdentifier: typeIdentifier)
    }

    private func copyMediaData(from provider: NSItemProvider, typeIdentifier: String) async -> String? {
        guard let inbox = SharedInbox.inboxDirectory else { return nil }
        let data: Data? = await withCheckedContinuation { continuation in
            let flag = OnceFlag()
            provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier) { data, _ in
                if flag.claim() { continuation.resume(returning: data) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20) {
                if flag.claim() { continuation.resume(returning: nil) }
            }
        }
        guard let data, !data.isEmpty else { return nil }
        let ext = UTType(typeIdentifier)?.preferredFilenameExtension ?? "jpg"
        let name = SharedInbox.makeMediaFileName(extension: ext)
        let destination = inbox.appendingPathComponent(name)
        do {
            try? FileManager.default.removeItem(at: destination)
            try data.write(to: destination, options: .atomic)
            return name
        } catch {
            return nil
        }
    }
}
