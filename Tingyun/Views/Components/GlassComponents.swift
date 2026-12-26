import SwiftUI
import UIKit

// MARK: - 背景

/// 深色柔和渐变背景，让 Liquid Glass 的折射与高光层次可见。
struct GlassBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.085)
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.11, blue: 0.26),
                    Color(red: 0.02, green: 0.05, blue: 0.11),
                    Color(red: 0.12, green: 0.05, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(red: 0.0, green: 0.72, blue: 0.95).opacity(0.30))
                .frame(width: 340, height: 340)
                .blur(radius: 85)
                .offset(x: -150, y: -270)
            Circle()
                .fill(Color(red: 0.60, green: 0.26, blue: 0.96).opacity(0.30))
                .frame(width: 320, height: 320)
                .blur(radius: 95)
                .offset(x: 160, y: -90)
            Circle()
                .fill(Color(red: 1.0, green: 0.45, blue: 0.35).opacity(0.15))
                .frame(width: 280, height: 280)
                .blur(radius: 95)
                .offset(x: -90, y: 330)
            LinearGradient(
                colors: [Color.black.opacity(0.25), Color.clear, Color.black.opacity(0.35)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - 玻璃修饰

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var interactive: Bool = true

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                content.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
            } else {
                content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.13), lineWidth: 0.8)
                )
                .shadow(color: Color.black.opacity(0.28), radius: 14, x: 0, y: 8)
        }
    }
}

struct GlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = 18

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.8)
                )
        }
    }
}

extension View {
    /// 可交互的玻璃卡片（iOS 26+：.glassEffect(.regular.interactive(), in: .rect(cornerRadius:))）
    func glassCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, interactive: true))
    }

    /// 面板玻璃（备注、输入框、统计卡片等非按钮区域）
    func glassPanel(cornerRadius: CGFloat = 18) -> some View {
        modifier(GlassPanelModifier(cornerRadius: cornerRadius))
    }

    @ViewBuilder
    func glassCapsuleBackground() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.13), lineWidth: 0.8))
        }
    }
}

// MARK: - 玻璃按钮

/// 使用系统原生 Liquid Glass 按钮样式（`.glassProminent`），低版本回退到 borderedProminent。
struct GlassProminentButton<Label: View>: View {
    private let action: () -> Void
    private let label: () -> Label

    init(action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.action = action
        self.label = label
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action, label: label)
                .buttonStyle(.glassProminent)
        } else {
            Button(action: action, label: label)
                .buttonStyle(.borderedProminent)
        }
    }
}

/// 使用系统原生 Liquid Glass 按钮样式（`.glass`），低版本回退到 bordered。
struct GlassButton<Label: View>: View {
    private let action: () -> Void
    private let label: () -> Label

    init(action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.action = action
        self.label = label
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action, label: label)
                .buttonStyle(.glass)
        } else {
            Button(action: action, label: label)
                .buttonStyle(.bordered)
        }
    }
}

struct GlassToolbarButton: View {
    let systemName: String
    var role: ButtonRole? = nil
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(role: role, action: action) {
                Image(systemName: systemName)
            }
            .buttonStyle(.glass)
        } else {
            Button(role: role, action: action) {
                Image(systemName: systemName)
            }
        }
    }
}

struct GlassProminentToolbarButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(title, action: action)
                .buttonStyle(.glassProminent)
        } else {
            Button(title, action: action)
                .buttonStyle(.borderedProminent)
        }
    }
}

/// 圆形玻璃图标按钮（用于全屏查看器的关闭按钮等）。
struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                icon
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
        } else {
            Button(action: action) {
                icon
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
    }

    private var icon: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .contentShape(Circle())
    }
}

// MARK: - 系统分享面板

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
