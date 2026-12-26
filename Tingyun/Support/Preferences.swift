import Foundation
import AVFoundation

/// 本地偏好（@AppStorage 使用的键与默认值）。
enum Preferences {
    static let webCoverStyleKey = "tingyun.webCoverStyle"
    static let videoQualityKey = "tingyun.videoQuality"
    static let homeLayoutKey = "tingyun.homeLayout"
    static let launchTargetKey = "tingyun.launchTarget"
    static let webTapOpensLinkKey = "tingyun.webTapOpensLink"
    static let welcomeSeenKey = "tingyun.welcomeSeen.v1"
}

/// 主页的显示方式：双列大图卡片 / 简洁列表。
enum HomeLayoutStyle: String, CaseIterable, Identifiable {
    case grid
    case list

    var id: String { rawValue }

    var title: String {
        switch self {
        case .grid: return "大图卡片"
        case .list: return "列表"
        }
    }

    var detail: String {
        switch self {
        case .grid: return "双列卡片，顶部显示缩略图或站点封面，信息更丰富。"
        case .list: return "每行一条，只显示标题和网址（文字显示摘要，媒体显示类型），更简洁。"
        }
    }

    static var current: HomeLayoutStyle {
        HomeLayoutStyle(rawValue: UserDefaults.standard.string(forKey: Preferences.homeLayoutKey) ?? "") ?? .grid
    }
}

/// 启动后的默认主页：内置分类或自定义分类。
enum LaunchTarget {
    static let customPrefix = "custom:"

    static var currentRaw: String {
        UserDefaults.standard.string(forKey: Preferences.launchTargetKey) ?? ClipFilter.all.rawValue
    }

    static func setBuiltin(_ filter: ClipFilter) {
        UserDefaults.standard.set(filter.rawValue, forKey: Preferences.launchTargetKey)
    }

    static func setCustom(_ id: UUID) {
        UserDefaults.standard.set(customPrefix + id.uuidString, forKey: Preferences.launchTargetKey)
    }

    static func customID(from raw: String) -> UUID? {
        guard raw.hasPrefix(customPrefix) else { return nil }
        return UUID(uuidString: String(raw.dropFirst(customPrefix.count)))
    }
}

/// 主页网页卡片封面的显示方式。
enum WebCoverStyle: String, CaseIterable, Identifiable {
    case domain      // 统一站点封面：按域名生成固定配色，双列更整齐
    case preview     // 网页预览图：抓到图片时显示图片，否则仍用站点封面

    var id: String { rawValue }

    var title: String {
        switch self {
        case .domain: return "统一站点封面"
        case .preview: return "网页预览图"
        }
    }

    var detail: String {
        switch self {
        case .domain: return "按域名生成固定配色的封面，不依赖网络图片，双列更整齐；详情页仍会显示抓取到的大图。"
        case .preview: return "抓取到预览图时在卡片上显示图片，没抓到的仍用站点封面兜底。"
        }
    }

    static var current: WebCoverStyle {
        WebCoverStyle(rawValue: UserDefaults.standard.string(forKey: Preferences.webCoverStyleKey) ?? "") ?? .domain
    }
}

/// 导入视频时的压缩档位（1080p 用 HEVC，720p 用 H.264）。
enum VideoQuality: String, CaseIterable, Identifiable {
    case original
    case fullHD
    case hd720

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "原画"
        case .fullHD: return "1080p"
        case .hd720: return "720p"
        }
    }

    var detail: String {
        switch self {
        case .original: return "保留原始文件，不压缩。"
        case .fullHD: return "HEVC 1080p 重编码，画质接近原片，4K 视频通常能缩小一半以上。"
        case .hd720: return "H.264 720p 重编码，体积更小、兼容性最好，适合以观看为主的长视频。"
        }
    }

    /// 对应的 AVAssetExportSession 预设；nil 表示不压缩。
    var presetName: String? {
        switch self {
        case .original: return nil
        case .fullHD: return AVAssetExportPresetHEVC1920x1080
        case .hd720: return AVAssetExportPreset1280x720
        }
    }

    static var current: VideoQuality {
        VideoQuality(rawValue: UserDefaults.standard.string(forKey: Preferences.videoQualityKey) ?? "") ?? .fullHD
    }
}
