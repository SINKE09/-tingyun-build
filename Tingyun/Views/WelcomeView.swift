import SwiftUI

/// 首次打开停云时的欢迎页（全屏）：动态极光背景、星点、环绕星轨与逐条浮出的功能卡片。
struct WelcomeView: View {
    let onFinish: () -> Void
    @State private var page = 0

    var body: some View {
        ZStack {
            WelcomeBackdrop()

            TabView(selection: $page) {
                WelcomeIntroPage(active: page == 0)
                    .tag(0)
                WelcomeFeaturesPage(active: page == 1)
                    .tag(1)
                WelcomeOrganizePage(active: page == 2)
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack {
            Spacer()
            if page < 2 {
                Button {
                    onFinish()
                } label: {
                    Text("跳过")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .frame(height: 44)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .animation(.easeInOut(duration: 0.2), value: page)
    }

    private var bottomBar: some View {
        VStack(spacing: 18) {
            HStack(spacing: 7) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(Color.white.opacity(page == index ? 0.95 : 0.28))
                        .frame(width: page == index ? 22 : 7, height: 7)
                }
            }
            .animation(.snappy(duration: 0.3), value: page)

            primaryButton
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 26)
        .animation(.snappy(duration: 0.3), value: page)
    }

    @ViewBuilder
    private var primaryButton: some View {
        if page == 2 {
            Button(action: onFinish) {
                HStack(spacing: 8) {
                    Text("开始使用")
                        .font(.system(size: 17, weight: .bold))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
            }
            .buttonStyle(WelcomeGlowButtonStyle())
        } else {
            Button {
                withAnimation(.snappy(duration: 0.32)) {
                    page += 1
                }
            } label: {
                HStack(spacing: 6) {
                    Text("下一步")
                        .font(.system(size: 16, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.white.opacity(0.10), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

/// 主按钮样式：蓝紫渐变 + 呼吸光晕 + 按压回弹。
struct WelcomeGlowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.10, green: 0.66, blue: 0.98),
                        Color(red: 0.42, green: 0.36, blue: 0.98)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
            .shadow(
                color: Color(red: 0.16, green: 0.62, blue: 0.98).opacity(configuration.isPressed ? 0.35 : 0.62),
                radius: configuration.isPressed ? 8 : 18,
                x: 0,
                y: 6
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

// MARK: - 动态背景

struct WelcomeBackdrop: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            Color(red: 0.030, green: 0.038, blue: 0.085)

            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.10, blue: 0.28),
                    Color(red: 0.02, green: 0.05, blue: 0.12),
                    Color(red: 0.13, green: 0.05, blue: 0.22)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            WelcomeStarfield()

            Circle()
                .fill(Color(red: 0.0, green: 0.62, blue: 1.0).opacity(0.36))
                .frame(width: 360, height: 360)
                .blur(radius: 90)
                .offset(x: drift ? -130 : -180, y: drift ? -260 : -190)

            Circle()
                .fill(Color(red: 0.56, green: 0.26, blue: 0.98).opacity(0.36))
                .frame(width: 340, height: 340)
                .blur(radius: 95)
                .offset(x: drift ? 160 : 110, y: drift ? -70 : -120)

            Circle()
                .fill(Color(red: 1.0, green: 0.42, blue: 0.45).opacity(0.18))
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: drift ? -80 : -10, y: drift ? 330 : 250)

            RadialGradient(
                colors: [Color.clear, Color.black.opacity(0.55)],
                center: .center,
                startRadius: 130,
                endRadius: 560
            )
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

/// 闪烁星点（Canvas + TimelineView，不占用交互）。
struct WelcomeStarfield: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<46 {
                    let seed = Double(index)
                    let rawX = sin(seed * 12.9898) * 43758.5453
                    let rawY = sin(seed * 78.233) * 12543.123
                    let px = abs(rawX - rawX.rounded(.towardZero)) * size.width
                    let py = abs(rawY - rawY.rounded(.towardZero)) * size.height
                    let speed = 0.55 + Double(index % 7) * 0.16
                    let twinkle = 0.5 + 0.5 * sin(time * speed + seed)
                    let radius = 0.7 + Double(index % 3) * 0.5
                    let rect = CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)
                    let opacity = 0.08 + 0.55 * twinkle
                    context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(opacity)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 页面 1：品牌与星轨

struct WelcomeIntroPage: View {
    let active: Bool
    @State private var show = false
    @State private var ringAngle = 0.0
    @State private var orbitAngle = 0.0
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 40)
            logoStage
            titleBlock
            Spacer(minLength: 90)
        }
        .padding(.horizontal, 28)
        .onAppear { start() }
        .onChange(of: active) { _, isActive in
            if isActive { start() }
        }
    }

    private func start() {
        guard active else { return }
        show = false
        ringAngle = 0
        orbitAngle = 0
        pulse = false
        withAnimation(.spring(response: 0.68, dampingFraction: 0.78).delay(0.10)) {
            show = true
        }
        withAnimation(.linear(duration: 9).repeatForever(autoreverses: false)) {
            ringAngle = 360
        }
        withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) {
            orbitAngle = 360
        }
        withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
            pulse = true
        }
    }

    private var logoStage: some View {
        ZStack {
            // 呼吸光晕
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 0.22, green: 0.66, blue: 1.0).opacity(0.60), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 150
                    )
                )
                .frame(width: 300, height: 300)
                .scaleEffect(pulse ? 1.14 : 0.88)
                .opacity(pulse ? 0.96 : 0.58)

            // 旋转锥形光环
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            Color.clear,
                            Color(red: 0.30, green: 0.82, blue: 1.0).opacity(0.95),
                            Color.clear,
                            Color(red: 0.72, green: 0.46, blue: 1.0).opacity(0.95),
                            Color.clear
                        ],
                        center: .center
                    ),
                    lineWidth: 2.4
                )
                .frame(width: 212, height: 212)
                .rotationEffect(.degrees(ringAngle))

            // 外圈轨道与星点
            ZStack {
                Circle()
                    .strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [3, 7]))
                    .frame(width: 264, height: 264)
                Circle()
                    .fill(Color.white)
                    .frame(width: 7, height: 7)
                    .shadow(color: Color(red: 0.4, green: 0.85, blue: 1.0), radius: 6)
                    .offset(y: -132)
                Circle()
                    .fill(Color(red: 0.85, green: 0.72, blue: 1.0))
                    .frame(width: 5, height: 5)
                    .offset(y: 132)
            }
            .rotationEffect(.degrees(orbitAngle))

            // App 图标
            Image("AppLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 122, height: 122)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.52), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: Color(red: 0.10, green: 0.55, blue: 0.95).opacity(0.56), radius: pulse ? 30 : 16, x: 0, y: 12)
                .scaleEffect(show ? 1.0 : 0.7)
                .opacity(show ? 1 : 0)
        }
        .frame(height: 300)
    }

    private var titleBlock: some View {
        VStack(spacing: 8) {
            Text(AppInfo.displayName)
                .font(.system(size: 42, weight: .heavy, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(red: 0.66, green: 0.88, blue: 1.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .opacity(show ? 1 : 0)
                .offset(y: show ? 0 : 18)

            Text("TINGYUN")
                .font(.system(size: 12, weight: .bold))
                .tracking(6)
                .foregroundStyle(Color.white.opacity(0.5))
                .opacity(show ? 1 : 0)
                .offset(y: show ? 0 : 14)

            Text(AppInfo.slogan)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.8))
                .padding(.top, 6)
                .opacity(show ? 1 : 0)
                .offset(y: show ? 0 : 14)
        }
    }
}

// MARK: - 页面 2：能收藏什么

struct WelcomeFeature: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
    let colors: [Color]
}

struct WelcomeFeaturesPage: View {
    let active: Bool
    @State private var show = false

    private let features: [WelcomeFeature] = [
        WelcomeFeature(
            icon: "link",
            title: "收藏网页链接",
            detail: "粘贴或从浏览器分享链接，自动抓取标题与预览图；抓不到时用按域名生成的站点封面兜底，离线也能看。",
            colors: [Color(red: 0.10, green: 0.60, blue: 0.96), Color(red: 0.32, green: 0.36, blue: 0.96)]
        ),
        WelcomeFeature(
            icon: "text.alignleft",
            title: "收藏文字笔记",
            detail: "像备忘录一样随手写标题与正文，自动保存，还能补充备注。",
            colors: [Color(red: 0.96, green: 0.56, blue: 0.26), Color(red: 0.72, green: 0.28, blue: 0.42)]
        ),
        WelcomeFeature(
            icon: "photo.on.rectangle.angled",
            title: "收藏图片与视频",
            detail: "从相册或文件导入，视频自动压缩省空间，点击即可全屏查看。",
            colors: [Color(red: 0.14, green: 0.72, blue: 0.64), Color(red: 0.10, green: 0.36, blue: 0.76)]
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 64)
            header
            VStack(spacing: 12) {
                ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                    WelcomeFeatureRow(feature: feature)
                        .opacity(show ? 1 : 0)
                        .offset(x: show ? 0 : 46)
                        .animation(
                            .spring(response: 0.55, dampingFraction: 0.82).delay(0.14 + Double(index) * 0.10),
                            value: show
                        )
                }
            }
            .padding(.horizontal, 20)
            Spacer(minLength: 96)
        }
        .onAppear { start() }
        .onChange(of: active) { _, isActive in
            if isActive { start() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("收藏，一切想留下的")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("三种最常用的内容，一个地方安静收好。")
                .font(.system(size: 14))
                .foregroundStyle(Color.white.opacity(0.64))
        }
        .padding(.horizontal, 26)
        .opacity(show ? 1 : 0)
        .offset(y: show ? 0 : 16)
        .animation(.easeOut(duration: 0.42), value: show)
    }

    private func start() {
        guard active else { return }
        show = false
        withAnimation { show = true }
    }
}

struct WelcomeFeatureRow: View {
    let feature: WelcomeFeature

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: feature.colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: feature.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            .shadow(color: feature.colors[0].opacity(0.45), radius: 8, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                Text(feature.detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.white.opacity(0.64))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 22)
    }
}

// MARK: - 页面 3：整理、备份与隐私

struct WelcomeOrganizePage: View {
    let active: Bool
    @State private var show = false

    private let tiles: [(icon: String, title: String, detail: String)] = [
        ("square.grid.2x2.fill", "四分类与自定义分类", "内置四分类，也能自己新建大分类，往里放网页、文字、媒体和任意文件。"),
        ("hand.draw.fill", "长按拖动与多选", "长按卡片直接拖动排序；整理模式里多选，批量置顶、移动或删除。"),
        ("list.bullet", "列表 / 大图随时切换", "大图卡片看封面，简洁列表只看标题和网址，两种显示自由切换。"),
        ("archivebox.fill", "备份带走", "导出 .tingyun 备份，换机或重装后合并、覆盖都能恢复。")
    ]

    private let gridColumns = [
        GridItem(.flexible(), spacing: 10, alignment: .top),
        GridItem(.flexible(), spacing: 10, alignment: .top)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 64)
            header
            LazyVGrid(columns: gridColumns, spacing: 10) {
                ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                    WelcomeTile(icon: tile.icon, title: tile.title, detail: tile.detail)
                        .opacity(show ? 1 : 0)
                        .scaleEffect(show ? 1 : 0.86)
                        .animation(
                            .spring(response: 0.55, dampingFraction: 0.8).delay(0.12 + Double(index) * 0.08),
                            value: show
                        )
                }
            }
            .padding(.horizontal, 20)
            privacyNote
            Spacer(minLength: 100)
        }
        .onAppear { start() }
        .onChange(of: active) { _, isActive in
            if isActive { start() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("整理、查找、带走都随你")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("好用的同时，收藏始终只属于你自己。")
                .font(.system(size: 14))
                .foregroundStyle(Color.white.opacity(0.64))
        }
        .padding(.horizontal, 26)
        .opacity(show ? 1 : 0)
        .offset(y: show ? 0 : 16)
        .animation(.easeOut(duration: 0.42), value: show)
    }

    private var privacyNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(red: 0.44, green: 0.86, blue: 1.0))
            Text("本地存储 · 无账号 · 无云同步 · 不收集任何数据")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.72))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06), in: Capsule())
        .padding(.horizontal, 20)
        .opacity(show ? 1 : 0)
        .animation(.easeOut(duration: 0.4).delay(0.45), value: show)
    }

    private func start() {
        guard active else { return }
        show = false
        withAnimation { show = true }
    }
}

struct WelcomeTile: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color(red: 0.50, green: 0.86, blue: 1.0))
            Text(title)
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.system(size: 11.5))
                .foregroundStyle(Color.white.opacity(0.6))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .glassPanel(cornerRadius: 20)
    }
}
