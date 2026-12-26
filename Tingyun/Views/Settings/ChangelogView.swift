import SwiftUI

/// 设置 → 更新日志：按版本列出新增功能与修复。
struct ChangelogView: View {
    var body: some View {
        SettingsPage {
            headerCard

            ForEach(Changelog.releases) { release in
                releaseCard(release)
            }

            Text("版本历史会随每次更新继续记录。\n© 2026 \(AppInfo.developer) · \(AppInfo.displayName)")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .navigationTitle("更新日志")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headerCard: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.14, green: 0.56, blue: 0.88).opacity(0.65),
                                Color(red: 0.44, green: 0.30, blue: 0.86).opacity(0.65)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text("停云的成长记录")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Text("当前版本 \(AppInfo.versionText) · 共 \(Changelog.releases.count) 个版本")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 22)
    }

    private func releaseCard(_ release: ChangelogRelease) -> some View {
        let isCurrent = release.version == Changelog.currentVersion
        return VStack(alignment: .leading, spacing: 12) {
            releaseHeader(release: release, isCurrent: isCurrent)

            Text(release.summary)
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.56))
                .lineSpacing(3)

            ForEach(release.items) { item in
                changeRow(item)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 24)
    }

    private func releaseHeader(release: ChangelogRelease, isCurrent: Bool) -> some View {
        HStack(spacing: 8) {
            Text("v\(release.version)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(
                        isCurrent
                            ? Color(red: 0.16, green: 0.62, blue: 0.94).opacity(0.85)
                            : Color.white.opacity(0.10)
                    )
                )
            if isCurrent {
                Text("当前版本")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color(red: 0.52, green: 0.88, blue: 1.0))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(red: 0.16, green: 0.62, blue: 0.94).opacity(0.18), in: Capsule())
            }
            Spacer(minLength: 4)
            Text(release.date)
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.42))
                .lineLimit(1)
        }
    }

    private func changeRow(_ item: ChangelogItem) -> some View {
        HStack(alignment: .top, spacing: 9) {
            HStack(spacing: 3) {
                Image(systemName: item.kind.symbol)
                    .font(.system(size: 8.5, weight: .bold))
                Text(item.kind.label)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(item.kind.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(item.kind.color.opacity(0.14), in: Capsule())
            .frame(width: 50, alignment: .leading)

            Text(item.text)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.76))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
