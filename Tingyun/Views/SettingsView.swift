import SwiftUI
import SwiftData

/// 设置首页：应用信息 + 分组二级菜单（外观与显示 / 视频与存储 / 备份导出与导入 / 关于停云 / 隐私政策）。
struct SettingsView: View {
    @Query private var items: [ClipItem]
    @Query private var folders: [ClipFolder]
    @Query private var categories: [CustomCategory]

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView {
                VStack(spacing: 16) {
                    profileCard
                    menuGroup(title: "个性化") {
                        SettingsNavRow(
                            icon: "paintbrush.fill",
                            title: "外观与显示",
                            subtitle: "主页布局、封面风格、启动默认页、点击行为"
                        ) {
                            AppearanceSettingsView()
                        }
                        SettingsDivider()
                        SettingsNavRow(
                            icon: "film.fill",
                            title: "视频与存储",
                            subtitle: "压缩档位、压缩已有视频、存储占用"
                        ) {
                            MediaSettingsView()
                        }
                    }
                    menuGroup(title: "数据") {
                        SettingsNavRow(
                            icon: "externaldrive.fill",
                            title: "备份导出与导入",
                            subtitle: ".tingyun 归档备份、合并/覆盖导入、剪贴板备用"
                        ) {
                            BackupSettingsView()
                        }
                    }
                    menuGroup(title: "关于") {
                        SettingsNavRow(
                            icon: "info.circle.fill",
                            title: "关于停云",
                            subtitle: "版本 \(AppInfo.versionText) · 开发者 \(AppInfo.developer)"
                        ) {
                            AboutView()
                        }
                        SettingsDivider()
                        SettingsNavRow(
                            icon: "clock.arrow.circlepath",
                            title: "更新日志",
                            subtitle: "每个版本的新增功能与问题修复"
                        ) {
                            ChangelogView()
                        }
                        SettingsDivider()
                        SettingsNavRow(
                            icon: "hand.raised.fill",
                            title: "隐私政策",
                            subtitle: "本地优先，不收集任何数据"
                        ) {
                            PrivacyPolicyView()
                        }
                    }

                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - 顶部信息卡

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image("AppLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 5)

                VStack(alignment: .leading, spacing: 4) {
                    Text(AppInfo.displayName)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(AppInfo.slogan)
                        .font(.system(size: 13))
                        .foregroundStyle(Color.white.opacity(0.65))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    HStack(spacing: 6) {
                        infoPill(icon: "number", text: "版本 \(AppInfo.versionText)")
                        infoPill(icon: "person.fill", text: "开发者 \(AppInfo.developer)")
                    }
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 7) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text("\(items.count) 条收藏 · \(categories.count) 个自定义分类 · \(folders.count) 个文件夹 · 仅存本机")
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.white.opacity(0.55))

            HStack(spacing: 8) {
                featurePill(icon: "lock.fill", text: "本地存储")
                featurePill(icon: "person.crop.circle.badge.xmark", text: "无账号")
                featurePill(icon: "icloud.slash", text: "无云同步")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 24)
    }

    private func infoPill(icon: String, text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .semibold))
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(Color.white.opacity(0.9))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.11), in: Capsule())
    }

    private func featurePill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(Color.white.opacity(0.8))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.08), in: Capsule())
    }

    // MARK: - 菜单分组

    private func menuGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.5))
                .padding(.horizontal, 6)
            VStack(spacing: 0) {
                content()
            }
            .glassPanel(cornerRadius: 22)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("\(AppInfo.displayName) \(AppInfo.englishName) · 版本 \(AppInfo.versionText)")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.45))
            Text("开发者：\(AppInfo.developer) · 联系作者 QQ：\(AppInfo.contactQQ)")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.35))
            Text("© 2026 \(AppInfo.developer)")
                .font(.system(size: 10.5))
                .foregroundStyle(Color.white.opacity(0.28))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}
