import SwiftUI

/// 导入前的「合并 / 覆盖」选择浮层。
///
/// 直接盖在页面内（不依赖二次弹出的 sheet / confirmationDialog），
/// 避免文件选择器关闭动画期间再弹系统弹窗被吞掉、看起来「点了没反应」。
struct ImportModeOverlay: View {
    let fileName: String
    let existingCount: Int
    let onMerge: () -> Void
    let onOverwrite: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onCancel() }

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.20, green: 0.72, blue: 0.98),
                                    Color(red: 0.45, green: 0.35, blue: 0.96)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)
                    Image(systemName: "square.and.arrow.down.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                }

                Text("选择导入方式")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)

                VStack(spacing: 4) {
                    Text(fileName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("当前已有 \(existingCount) 条收藏")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.55))
                }

                VStack(spacing: 10) {
                    GlassProminentButton(action: onMerge) {
                        VStack(spacing: 3) {
                            Label("合并导入", systemImage: "rectangle.stack.badge.plus")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("保留现有收藏，重复的条目会自动跳过")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.opacity(0.82))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                    }

                    GlassButton(action: onOverwrite) {
                        VStack(spacing: 3) {
                            Label("覆盖导入", systemImage: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color(red: 1.0, green: 0.56, blue: 0.52))
                            Text("先清空现有收藏和文件夹，再导入归档内容")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.opacity(0.62))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                    }

                    Button("取消", action: onCancel)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.68))
                        .padding(.top, 4)
                        .buttonStyle(.plain)
                }
            }
            .padding(20)
            .frame(maxWidth: 350)
            .glassPanel(cornerRadius: 28)
            .padding(.horizontal, 24)
            .shadow(color: Color.black.opacity(0.4), radius: 30, x: 0, y: 16)
        }
    }
}
