import SwiftUI

/// 更新日志里的一条改动。
struct ChangelogItem: Identifiable {
    enum Kind {
        case feature   // 新增
        case improve   // 改进
        case fix       // 修复

        var label: String {
            switch self {
            case .feature: return "新增"
            case .improve: return "改进"
            case .fix: return "修复"
            }
        }

        var symbol: String {
            switch self {
            case .feature: return "sparkles"
            case .improve: return "arrow.up.right.circle.fill"
            case .fix: return "wrench.adjustable.fill"
            }
        }

        var color: Color {
            switch self {
            case .feature: return Color(red: 0.30, green: 0.80, blue: 0.98)
            case .improve: return Color(red: 0.66, green: 0.58, blue: 1.00)
            case .fix: return Color(red: 0.42, green: 0.88, blue: 0.62)
            }
        }
    }

    let id = UUID()
    let kind: Kind
    let text: String
}

/// 一个版本的更新记录。
struct ChangelogRelease: Identifiable {
    let id = UUID()
    let version: String
    let date: String
    let summary: String
    let items: [ChangelogItem]
}

/// 停云的版本历史（新版本排在最前）。
enum Changelog {
    static let currentVersion = AppInfo.version

    static let releases: [ChangelogRelease] = [
        ChangelogRelease(
            version: "1.4.0",
            date: "2026年12月27日",
            summary: "更顺手的主页交互：欢迎页、点网页直接打开、长按直接拖动排序、标题随手改，并重做分享链路。",
            items: [
                ChangelogItem(kind: .feature, text: "首次打开停云时的动态欢迎页：光晕背景、环绕星点与逐条浮出的功能卡片，快速了解网页、文字、图片视频收藏与整理备份能力。"),
                ChangelogItem(kind: .feature, text: "设置 → 外观与显示新增「点击网页收藏时直接打开原网页」：开启后点击网页卡片或列表项直接跳转对应网址，长按菜单可进入「查看详情与编辑」。"),
                ChangelogItem(kind: .feature, text: "详情页标题可直接点击修改并自动保存（所有类型）；手动改过的网页标题不会再被「重新抓取网页预览」覆盖。"),
                ChangelogItem(kind: .feature, text: "设置 → 关于新增「更新日志」，记录每个版本的新增功能与问题修复。"),
                ChangelogItem(kind: .feature, text: "「关于停云」、设置页与隐私政策补充作者联系方式：QQ 206055469，并支持一键复制。"),
                ChangelogItem(kind: .improve, text: "主页里长按卡片即可直接拖动调整顺序，不必先进入整理模式；置顶项仍始终排在最前。整理模式保留，用于多选批量置顶、移动与删除。"),
                ChangelogItem(kind: .fix, text: "修复从浏览器分享网页到停云无法正常添加：分享扩展新增「URL 内嵌载荷」通道（tingyun://import），并与 App Group 队列、剪贴板通道三重兜底；同时支持只提供纯文本链接的浏览器，读取增加超时保护。"),
                ChangelogItem(kind: .fix, text: "修复列表显示模式下左侧小封面被裁切得残缺不全：改为按行高单独排版的小封面，缩略图统一等比填充并居中裁剪。")
            ]
        ),
        ChangelogRelease(
            version: "1.3.0",
            date: "2026年12月27日",
            summary: "自定义分类、任意文件、列表/大图切换与设置二级菜单。",
            items: [
                ChangelogItem(kind: .feature, text: "整理模式：拖动排序、多选批量置顶 / 移动 / 删除，可把多条收藏批量移入现有文件夹或新建文件夹。"),
                ChangelogItem(kind: .feature, text: "自定义大分类：顶部芯片栏可新建、重命名、删除自定义分类；分类内可导入任意类型的文件（PDF、文档、压缩包等），并用 QuickLook 全屏预览。"),
                ChangelogItem(kind: .feature, text: "主页显示方式可选「大图卡片」或「简洁列表」，列表只显示标题和网址（文字显示摘要，媒体与文件显示类型）。"),
                ChangelogItem(kind: .feature, text: "启动后的默认主页：可选内置分类或任意自定义分类，下次启动生效。"),
                ChangelogItem(kind: .feature, text: "设置页改为分组二级菜单：外观与显示、视频与存储、备份导出与导入、关于停云、隐私政策，并标注开发者「森科」与版本号。"),
                ChangelogItem(kind: .feature, text: ".tingyun 备份格式升级为 v3：包含自定义分类、拖动排序、任意文件，仍兼容 v1 / v2 旧备份。"),
                ChangelogItem(kind: .fix, text: "修复 IPA 打包结构缺少 Payload/ 目录的问题，兼容更多安装工具。")
            ]
        ),
        ChangelogRelease(
            version: "1.2.0",
            date: "2026年12月27日",
            summary: "导入体验修复：选文件、选导入方式都更可靠。",
            items: [
                ChangelogItem(kind: .fix, text: "修复导入 .tingyun 时文件可选但点击无反应：改用原生 UIDocumentPickerViewController 选择文件。"),
                ChangelogItem(kind: .fix, text: "修复选完文件后「合并 / 覆盖」弹窗被系统吞掉：改为页面内玻璃浮层，必定可见。"),
                ChangelogItem(kind: .feature, text: "在「文件」App 里点开或分享 .tingyun 文件时，自动切到停云并弹出导入方式选择。")
            ]
        ),
        ChangelogRelease(
            version: "1.1.0",
            date: "2026年12月27日",
            summary: "观感统一、文件夹、视频压缩与分享兜底。",
            items: [
                ChangelogItem(kind: .feature, text: "网页卡片改用统一的「站点封面」：按域名生成固定配色与字母标，不再因抓不到预览图而观感割裂；设置里可切换回「网页预览图」。"),
                ChangelogItem(kind: .fix, text: "各分类下只显示对应的添加按钮（例如图片分类下不再出现添加网页）。"),
                ChangelogItem(kind: .feature, text: "大分类内可新建小文件夹，用于分类存放网页等收藏，支持重命名与删除。"),
                ChangelogItem(kind: .feature, text: "视频压缩档位（原画 / 1080p HEVC / 720p）并支持一键压缩已有视频，节省存储空间。"),
                ChangelogItem(kind: .fix, text: "导入 .tingyun 时无法选中对应文件的问题优化（文件选择与类型声明调整）。"),
                ChangelogItem(kind: .fix, text: "桌面图标与设置页图标统一为同一张新绘制的图标。"),
                ChangelogItem(kind: .fix, text: "浏览器分享到停云偶发失败：增加没有 App Group 权限时的剪贴板 + URL Scheme 转交通道。")
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            date: "2026年12月26日",
            summary: "停云首次发布。",
            items: [
                ChangelogItem(kind: .feature, text: "收藏网页链接：LinkPresentation 自动抓取标题与预览图，离线可看。"),
                ChangelogItem(kind: .feature, text: "收藏文字：像备忘录一样新建与编辑标题、正文，自动保存。"),
                ChangelogItem(kind: .feature, text: "收藏图片与视频：从相册或文件导入，缩略图预览，点击全屏查看。"),
                ChangelogItem(kind: .feature, text: "主页顶部「全部 / 网页 / 视频图片 / 文字」分类切换与数量角标，双列卡片流。"),
                ChangelogItem(kind: .feature, text: "详情页支持置顶、删除、编辑备注、重新抓取网页预览。"),
                ChangelogItem(kind: .feature, text: "导出与导入 .tingyun 备份（合并 / 覆盖两种模式），支持系统分享面板。"),
                ChangelogItem(kind: .feature, text: "Liquid Glass 液态玻璃界面（iOS 26+ 原生玻璃效果，低版本毛玻璃回退）与分享扩展。")
            ]
        )
    ]
}
