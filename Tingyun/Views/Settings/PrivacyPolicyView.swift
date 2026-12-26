import SwiftUI

/// 设置 → 隐私政策（本地纯文本，不联网）。
struct PrivacyPolicyView: View {
    private struct Section: Identifiable {
        let id = UUID()
        let title: String
        let paragraphs: [String]
    }

    private let sections: [Section] = [
        Section(title: "一、概述", paragraphs: [
            "停云（Tingyun，以下简称「本应用」）是一款本地优先的个人收藏工具，由开发者森科独立开发。我们把「你的数据属于你自己」作为首要原则：本应用不要求注册账号，不提供云同步，也不会把你的收藏上传到任何服务器。",
            "本隐私政策说明本应用如何处理你的信息，以及你可以如何管理这些数据。使用本应用即表示你已阅读并理解本政策。"
        ]),
        Section(title: "二、我们收集的信息", paragraphs: [
            "本应用不收集、不上传、不出售任何个人信息。",
            "本应用不包含账号体系、统计分析 SDK、广告 SDK 或任何第三方追踪组件，也不会申请设备标识符（IDFA/IDFV）或读取通讯录、定位等信息。"
        ]),
        Section(title: "三、仅保存在你设备上的数据", paragraphs: [
            "你收藏的网页链接、标题、预览图；",
            "你记录的文字、备注；",
            "你导入的图片、视频，以及自定义分类中导入的任何文件；",
            "自定义大分类、小文件夹、排序位置、置顶状态等整理信息；",
            "你的偏好设置（显示方式、封面风格、视频压缩档位、启动默认页等）。",
            "以上数据全部保存在本机的 App 沙盒内，只有你本人可以在本设备上访问。卸载本应用会同时删除这些数据。"
        ]),
        Section(title: "四、联网行为", paragraphs: [
            "本应用仅在以下情况访问网络：收藏或重新抓取网页预览时，由系统框架（LinkPresentation）请求你提供的网页地址，以获取标题、摘要和预览图；以及当你主动点击「打开原网页」时，由系统浏览器访问该链接。",
            "上述请求直接发往对应的网站，本应用不会将请求内容发送给开发者或任何第三方服务器。"
        ]),
        Section(title: "五、权限与系统能力说明", paragraphs: [
            "相册：仅在你主动选择图片或视频时，通过系统照片选择器读取你选中的项目，本应用无法访问未选择的内容。",
            "文件：仅在你主动导入或导出备份时，通过系统文件选择器访问你指定的文件，不会扫描你的其他文件。",
            "剪贴板：用于分享扩展在没有 App Group 权限时向你转交分享内容，以及你在应用内主动粘贴链接；导入完成后本应用会清空自己写入的剪贴板内容。",
            "分享扩展：你从 Safari、相册、备忘录等 App 分享到「停云」的内容会先暂存在共享容器中，再由本应用读取并保存到本机。"
        ]),
        Section(title: "六、备份文件的导入与导出", paragraphs: [
            "导出的 .tingyun 备份文件由你主动生成并保存在你选择的位置。该文件包含你的收藏内容、缩略图以及媒体和文件原文件，请妥善保管，避免分享给不可信的人。",
            "导入备份时，本应用只解析你选择的归档文件并在本机重建收藏，不会将归档上传到网络。"
        ]),
        Section(title: "七、数据删除", paragraphs: [
            "你可以随时在应用内删除单条收藏、文件夹或自定义分类，删除时关联的媒体与文件会一并从沙盒移除；",
            "「覆盖导入」会先清空当前全部收藏、文件夹和自定义分类；",
            "卸载本应用将删除本机保存的全部数据。"
        ]),
        Section(title: "八、未成年人保护", paragraphs: [
            "本应用不面向未成年人收集任何个人信息，也不会采集任何可识别个人身份的数据。"
        ]),
        Section(title: "九、政策更新", paragraphs: [
            "如果本应用的功能发生变化（例如未来新增需要联网或需要新权限的功能），我们会在更新版本时同步更新本政策，并在应用内「关于停云 → 隐私政策」中展示最新内容。"
        ]),
        Section(title: "十、联系我们", paragraphs: [
            "本应用由开发者森科独立维护。如果你对本隐私政策有任何疑问、建议或投诉，可以通过 QQ：\(AppInfo.contactQQ) 联系作者（添加时请注明「停云」）。",
            "你获取本应用的渠道与本应用内的「关于停云 → 联系作者」页面也提供同样的联系方式。"
        ])
    ]

    var body: some View {
        SettingsPage {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(red: 0.36, green: 0.82, blue: 0.98))
                    Text("停云隐私政策")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                }
                Text("生效日期：\(AppInfo.privacyUpdatedDate) · 开发者：\(AppInfo.developer)")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.5))
                Text("一句话版本：停云不收集你的任何数据，所有收藏只保存在这台 iPhone 上。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineSpacing(3)
                    .padding(.top, 2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel(cornerRadius: 24)

            ForEach(sections) { section in
                SettingsCard(icon: "doc.text.fill", title: section.title) {
                    ForEach(section.paragraphs.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 7) {
                            Circle()
                                .fill(Color.white.opacity(0.28))
                                .frame(width: 4, height: 4)
                                .padding(.top, 6)
                            Text(section.paragraphs[index])
                                .font(.system(size: 12.5))
                                .foregroundStyle(Color.white.opacity(0.72))
                                .lineSpacing(3)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Text("© 2026 \(AppInfo.developer) · \(AppInfo.displayName)")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.38))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .navigationTitle("隐私政策")
        .navigationBarTitleDisplayMode(.inline)
    }
}
