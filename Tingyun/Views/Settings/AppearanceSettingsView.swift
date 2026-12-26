import SwiftUI
import SwiftData

/// 设置 → 外观与显示：主页布局、网页封面、启动默认页。
struct AppearanceSettingsView: View {
    @AppStorage(Preferences.homeLayoutKey) private var homeLayoutRaw = HomeLayoutStyle.grid.rawValue
    @AppStorage(Preferences.webCoverStyleKey) private var webCoverRaw = WebCoverStyle.domain.rawValue
    @AppStorage(Preferences.launchTargetKey) private var launchTargetRaw = ClipFilter.all.rawValue
    @AppStorage(Preferences.webTapOpensLinkKey) private var webTapOpensLink = false
    @Query(sort: \CustomCategory.createdAt) private var categories: [CustomCategory]

    private var homeLayout: HomeLayoutStyle {
        HomeLayoutStyle(rawValue: homeLayoutRaw) ?? .grid
    }

    private var webCoverStyle: WebCoverStyle {
        WebCoverStyle(rawValue: webCoverRaw) ?? .domain
    }

    var body: some View {
        SettingsPage {
            SettingsCard(icon: "square.grid.2x2.fill", title: "主页显示方式") {
                HStack(spacing: 8) {
                    ForEach(HomeLayoutStyle.allCases) { style in
                        OptionChip(title: style.title, isSelected: homeLayout == style) {
                            homeLayoutRaw = style.rawValue
                        }
                    }
                    Spacer(minLength: 0)
                }
                Text(homeLayout.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .lineSpacing(3)
                Text("「大图卡片」是双列卡片流，顶部显示缩略图或站点封面；「列表」每行只显示标题和网址（文字显示摘要、媒体和文件显示类型），更简洁。")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.42))
                    .lineSpacing(2)
            }

            SettingsCard(icon: "photo.fill", title: "网页卡片封面") {
                HStack(spacing: 8) {
                    ForEach(WebCoverStyle.allCases) { style in
                        OptionChip(title: style.title, isSelected: webCoverStyle == style) {
                            webCoverRaw = style.rawValue
                        }
                    }
                    Spacer(minLength: 0)
                }
                Text(webCoverStyle.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .lineSpacing(3)
                Text("详情页始终显示抓取到的大图；列表显示方式不使用封面。")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.42))
            }

            SettingsCard(icon: "hand.tap.fill", title: "点击网页收藏时") {
                Toggle(isOn: $webTapOpensLink) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("直接打开原网页")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("长按卡片可在菜单里进入详情编辑")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.white.opacity(0.5))
                    }
                }
                .tint(Color(red: 0.20, green: 0.72, blue: 0.98))

                Text(webTapOpensLink
                     ? "已开启：在主页（卡片或列表、内置或自定义分类）点击网页收藏会直接跳转到对应网址；长按弹出菜单，第一项「打开原网页」或「查看详情与编辑」可进入详情页修改标题、备注等。"
                     : "已关闭：点击网页收藏会先进入详情页，可查看预览、修改标题与备注、重新抓取预览。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .lineSpacing(3)
            }

            SettingsCard(icon: "house.fill", title: "启动后的默认主页") {
                Text("每次打开停云时，自动切到选中的分类。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))

                Text("内置分类")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.8))
                HStack(spacing: 8) {
                    ForEach(ClipFilter.allCases) { filter in
                        OptionChip(title: filter.title, isSelected: launchTargetRaw == filter.rawValue) {
                            launchTargetRaw = filter.rawValue
                        }
                    }
                    Spacer(minLength: 0)
                }

                if !categories.isEmpty {
                    Text("自定义分类")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.8))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories) { category in
                                OptionChip(
                                    title: category.name,
                                    isSelected: launchTargetRaw == LaunchTarget.customPrefix + category.id.uuidString
                                ) {
                                    launchTargetRaw = LaunchTarget.customPrefix + category.id.uuidString
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .scrollClipDisabled()
                }

                Text(startupDetailText)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.45))
                    .lineSpacing(2)
            }
        }
        .navigationTitle("外观与显示")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var startupDetailText: String {
        if let cid = LaunchTarget.customID(from: launchTargetRaw) {
            if let category = categories.first(where: { $0.id == cid }) {
                return "当前设置：启动后默认进入自定义分类「\(category.name)」。下次启动停云时生效。"
            }
            return "所选自定义分类已被删除，启动时会回到「全部」。"
        }
        if let filter = ClipFilter(rawValue: launchTargetRaw) {
            return "当前设置：启动后默认进入「\(filter.title)」。下次启动停云时生效。"
        }
        return "下次启动停云时生效。"
    }
}
