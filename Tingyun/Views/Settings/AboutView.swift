import SwiftUI
import UIKit

/// 设置 → 关于停云：应用信息、版本、开发者、功能简介、联系作者与隐私政策入口。
struct AboutView: View {
    @State private var copiedQQ = false

    var body: some View {
        SettingsPage {
            VStack(spacing: 12) {
                Image("AppLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
                    )
                    .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 8)

                Text(AppInfo.displayName)
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(AppInfo.slogan)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white.opacity(0.62))

                HStack(spacing: 8) {
                    pill(icon: "number", text: "版本 \(AppInfo.versionText)")
                    pill(icon: "person.fill", text: "开发者 \(AppInfo.developer)")
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .glassPanel(cornerRadius: 26)

            SettingsCard(icon: "info.circle.fill", title: "版本信息") {
                SettingsInfoRow(title: "应用名称", value: "\(AppInfo.displayName)（\(AppInfo.englishName)）")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "版本号", value: AppInfo.versionText)
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "开发者", value: AppInfo.developer)
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "Bundle ID", value: "com.tingyun.app")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "最低系统", value: "iOS 17.0")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "液态玻璃效果", value: "iOS 26.0 及以上启用，低版本自动回退毛玻璃")
            }

            SettingsCard(icon: "sparkles", title: "停云能做什么") {
                featureRow(icon: "link", text: "收藏网页链接：自动抓取标题和预览图，抓不到时使用按域名生成的站点封面，离线也能看。")
                featureRow(icon: "text.alignleft", text: "收藏文字：像备忘录一样新建、编辑标题与正文，自动保存，还能写备注。")
                featureRow(icon: "photo.on.rectangle.angled", text: "收藏图片和视频：从相册或文件导入，视频自动压缩节省空间，点开即可全屏查看。")
                featureRow(icon: "tag.fill", text: "内置「全部 / 网页 / 视频图片 / 文字」分类，也能自己新建大分类并导入任意类型的文件。")
                featureRow(icon: "square.grid.2x2.fill", text: "双列大图卡片或简洁列表随你切换，可自定义启动后的默认主页，点右上角「整理」还能拖动排序和批量多选。")
                featureRow(icon: "archivebox.fill", text: "导出 / 导入 .tingyun 备份：合并或覆盖两种模式，支持自定义分类与文件，归档只保存在你自己的设备上。")
            }

            SettingsCard(icon: "lock.shield.fill", title: "隐私与数据") {
                Text("停云是本地优先的工具：没有账号、没有云同步、不接入任何第三方统计或广告 SDK，收藏内容只保存在这台 iPhone 上。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.62))
                    .lineSpacing(3)
                NavigationLink {
                    PrivacyPolicyView()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "hand.raised.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(red: 0.36, green: 0.82, blue: 0.98))
                        Text("查看隐私政策")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.3))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 12)
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            contactCard

            Text("© 2026 \(AppInfo.developer) · \(AppInfo.displayName) \(AppInfo.englishName)\n保留所有权利")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .navigationTitle("关于停云")
        .navigationBarTitleDisplayMode(.inline)
        .alert("已复制 QQ 号", isPresented: $copiedQQ) {
            Button("好", role: .cancel) {}
        } message: {
            Text("QQ：\(AppInfo.contactQQ)\n打开 QQ 搜索该号码即可联系作者。")
        }
    }

    // MARK: - 联系作者

    private var contactCard: some View {
        SettingsCard(icon: "bubble.left.and.bubble.right.fill", title: "联系作者") {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.18, green: 0.66, blue: 0.98).opacity(0.22))
                    Image(systemName: "message.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(red: 0.48, green: 0.84, blue: 1.0))
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 3) {
                    Text("作者 \(AppInfo.developer) · QQ")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text(AppInfo.contactQQ)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 6)
                Button {
                    UIPasteboard.general.string = AppInfo.contactQQ
                    copiedQQ = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10, weight: .semibold))
                        Text("复制")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            Text("使用中遇到问题、发现 Bug，或者有功能建议，欢迎加 QQ 反馈（注明「停云」）。")
                .font(.system(size: 11.5))
                .foregroundStyle(Color.white.opacity(0.5))
                .lineSpacing(3)
        }
    }

    private func pill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(Color.white.opacity(0.82))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.09), in: Capsule())
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(red: 0.36, green: 0.82, blue: 0.98))
                .frame(width: 20, height: 18)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.74))
                .lineSpacing(3)
            Spacer(minLength: 0)
        }
    }
}
