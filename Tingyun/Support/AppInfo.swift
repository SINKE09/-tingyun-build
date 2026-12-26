import Foundation

/// App 基本信息（关于页、设置页与隐私政策使用）。
enum AppInfo {
    static let displayName = "停云"
    static let englishName = "Tingyun"
    static let developer = "森科"
    static let contactQQ = "206055469"
    static let slogan = "把想留下的，安静地收藏起来。"
    static let privacyUpdatedDate = "2026年12月27日"

    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    /// 例如「v1.3.0 (4)」。
    static var versionText: String {
        "v\(version) (\(build))"
    }
}
