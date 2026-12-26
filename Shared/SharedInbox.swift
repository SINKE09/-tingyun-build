import Foundation

/// 主 App 与分享扩展之间唯一的通信通道。
/// 扩展只负责把条目写进 App Group 的 UserDefaults 队列，
/// 媒体文件则复制到 App Group 容器的 Inbox 目录，主 App 启动/回到前台时统一消费。
enum SharedInbox {
    static let appGroupID = "group.com.tingyun.app"
    static let queueKey = "tingyun.share.queue.v1"

    /// 没有 App Group 权限（例如自签安装）时的备用通道：
    /// 扩展把内容写成自定义剪贴板类型，再通过 tingyun://handoff 唤起主 App 读取。
    static let handoffPasteboardType = "com.tingyun.app.handoff.v1"
    static let handoffURL = URL(string: "tingyun://handoff")
    static let handoffPerFileLimit = 12 * 1024 * 1024
    static let handoffTotalLimit = 16 * 1024 * 1024

    /// v1.4 新增的第三通道：把载荷（条目 + 小体积媒体）直接编码进 URL：
    /// tingyun://import?d=<base64url(JSON)>
    /// 不依赖 App Group、不触碰剪贴板、不会触发「允许粘贴」系统提示。
    static let inboxURL = URL(string: "tingyun://inbox")
    static let importURLMaxEncodedLength = 60_000

    struct Entry: Codable, Identifiable {
        var id: UUID = UUID()
        var kind: String          // "web" | "text" | "image" | "video"
        var title: String
        var content: String       // web: URL；text: 正文；image/video: 共享 Inbox 内的文件名
        var createdAt: Date = Date()
    }

    /// 剪贴板备用通道的载荷：条目 + 内联的媒体文件数据。
    struct HandoffPayload: Codable {
        var version: Int = 1
        var entries: [Entry]
        var files: [HandoffFile]
    }

    struct HandoffFile: Codable {
        var name: String
        var data: Data
    }

    static func encodeHandoff(payload: HandoffPayload) -> Data? {
        try? JSONEncoder().encode(payload)
    }

    static func decodeHandoff(_ data: Data) -> HandoffPayload? {
        guard let payload = try? JSONDecoder().decode(HandoffPayload.self, from: data) else { return nil }
        return payload
    }

    // MARK: - URL 内嵌载荷通道

    /// 把载荷编码成 tingyun://import?d=…；超过长度上限时返回 nil（需要走 App Group 或剪贴板）。
    static func makeImportURL(payload: HandoffPayload) -> URL? {
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        let encoded = base64URLEncode(data)
        guard !encoded.isEmpty, encoded.count <= importURLMaxEncodedLength else { return nil }
        return URL(string: "tingyun://import?d=" + encoded)
    }

    static func decodeImportURL(_ url: URL) -> HandoffPayload? {
        guard url.scheme?.lowercased() == "tingyun", url.host?.lowercased() == "import" else { return nil }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let value = components.queryItems?.first(where: { $0.name == "d" })?.value,
              let data = base64URLDecode(value) else { return nil }
        return decodeHandoff(data)
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func base64URLDecode(_ string: String) -> Data? {
        var value = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = value.count % 4
        if remainder > 0 {
            value += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: value)
    }

    /// 从纯文本里找出第一个 http(s) 链接：有些浏览器 / App 分享时只给纯文本（内容就是链接）。
    static func firstWebURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        for match in detector.matches(in: text, options: [], range: range) {
            guard let url = match.url,
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = url.host, !host.isEmpty else { continue }
            return url
        }
        return nil
    }

    /// 只接受纯文件名，拒绝任何路径分隔符或 ".."，防止剪贴板载荷被构造成路径穿越。
    static func safeFileName(_ name: String) -> String? {
        let trimmed = name.trimmed
        guard !trimmed.isEmpty, trimmed == (trimmed as NSString).lastPathComponent,
              !trimmed.contains(".."), !trimmed.contains("/"), !trimmed.contains("\\"),
              !trimmed.contains("\0") else { return nil }
        return trimmed
    }

    private static let lock = NSLock()

    static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static var inboxDirectory: URL? {
        guard let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            return nil
        }
        let dir = base.appendingPathComponent("Inbox", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            } catch {
                return nil
            }
        }
        return dir
    }

    static func mediaURL(fileName: String) -> URL? {
        inboxDirectory?.appendingPathComponent(fileName)
    }

    @discardableResult
    static func enqueue(_ entries: [Entry]) -> Bool {
        guard !entries.isEmpty, let defaults else { return false }
        lock.lock()
        defer { lock.unlock() }
        var queue = readQueue(defaults)
        queue.append(contentsOf: entries)
        guard let data = try? JSONEncoder().encode(queue) else { return false }
        defaults.set(data, forKey: queueKey)
        defaults.synchronize()
        return true
    }

    static func dequeueAll() -> [Entry] {
        guard let defaults else { return [] }
        lock.lock()
        defer { lock.unlock() }
        let queue = readQueue(defaults)
        if !queue.isEmpty {
            defaults.removeObject(forKey: queueKey)
            defaults.synchronize()
        }
        return queue
    }

    private static func readQueue(_ defaults: UserDefaults) -> [Entry] {
        guard let data = defaults.data(forKey: queueKey) else { return [] }
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return entries
    }

    static func makeMediaFileName(extension ext: String) -> String {
        let clean = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        let suffix = clean.isEmpty ? "dat" : clean
        return UUID().uuidString.lowercased() + "." + suffix
    }

    static func autoTitle(for text: String) -> String {
        let firstLine = text.split(whereSeparator: { $0.isNewline }).first.map(String.init) ?? text
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "分享的文字" }
        return String(trimmed.prefix(24))
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedNonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
