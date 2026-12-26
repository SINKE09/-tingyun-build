import Foundation
import Combine

/// 从系统「文件」App 通过「打开方式 / 分享 → 停云」交给本 App 的归档文件，
/// 需要从根视图传到设置页去弹导入方式选择。
@MainActor
final class ImportCenter: ObservableObject {
    static let shared = ImportCenter()

    /// 待处理的文件 URL（非 nil 时设置页会接管并弹出导入方式选择）。
    @Published var pendingURL: URL?

    private init() {}

    func enqueue(_ url: URL) {
        pendingURL = url
    }

    /// 取出并清空待处理文件，避免重复弹出。
    func takePendingURL() -> URL? {
        guard let url = pendingURL else { return nil }
        pendingURL = nil
        return url
    }
}
