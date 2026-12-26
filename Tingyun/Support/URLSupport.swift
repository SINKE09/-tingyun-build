import Foundation

enum URLSupport {
    /// 把用户输入整理成可请求的 http/https URL。
    static func normalized(_ input: String) -> URL? {
        let text = input.trimmed
        guard !text.isEmpty else { return nil }

        // 整段都是链接（没有空白）时按原样补全 https，避免被数据检测器改成 http。
        if !text.contains(where: { $0.isWhitespace }) {
            return makeURL(from: text)
        }
        // 粘贴的是「标题 + 链接」这类分享文字时，自动提取其中的 http(s) 链接。
        return detectFirstURL(in: text)
    }

    private static func makeURL(from text: String) -> URL? {
        var candidate = text
        if !candidate.contains("://") {
            candidate = "https://" + candidate
        }
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host,
              !host.isEmpty,
              host.contains(".") || host.lowercased() == "localhost" else {
            return nil
        }
        return url
    }

    static func detectFirstURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        for match in matches {
            guard let url = match.url,
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = url.host, !host.isEmpty else { continue }
            return url
        }
        return nil
    }

    static func displayHost(for string: String) -> String {
        if let url = normalized(string), let host = url.host {
            return host.replacingOccurrences(of: "www.", with: "")
        }
        let text = string.trimmed
        return text.isEmpty ? "网页链接" : String(text.prefix(28))
    }
}
