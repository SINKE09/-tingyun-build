import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var handoffNotice: String?
    @State private var selectedTab = 0

    @AppStorage(Preferences.welcomeSeenKey) private var welcomeSeen = false
    @State private var showWelcome = false

    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                NavigationStack {
                    HomeView()
                }
                .tabItem {
                    Label("收藏", systemImage: "square.grid.2x2.fill")
                }
                .tag(0)

                NavigationStack {
                    SettingsView()
                }
                .tabItem {
                    Label("设置", systemImage: "gearshape.fill")
                }
                .tag(1)
            }

            // 全局导入浮层（选择合并/覆盖、进度、结果统计），不依赖二次系统弹窗。
            ImportHostView()
        }
        .task {
            await InboxProcessor.shared.processPending(context: context)
        }
        .onAppear {
            presentWelcomeIfNeeded()
        }
        .fullScreenCover(isPresented: $showWelcome) {
            WelcomeView {
                welcomeSeen = true
                showWelcome = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    await InboxProcessor.shared.processPending(context: context)
                }
            }
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .alert("分享到停云", isPresented: Binding(
            get: { handoffNotice != nil },
            set: { newValue in if !newValue { handoffNotice = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(handoffNotice ?? "")
        }
    }

    // MARK: - 首次欢迎

    private func presentWelcomeIfNeeded() {
        guard !welcomeSeen else { return }
        // 稍等主界面渲染完成后再弹出，避免冷启动时与 Tab 栏动画互相争抢。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            guard !welcomeSeen else { return }
            withAnimation(.easeInOut(duration: 0.3)) {
                showWelcome = true
            }
        }
    }

    // MARK: - 外部唤起

    private func handleIncomingURL(_ url: URL) {
        // 从「文件」App 点开 / 分享到停云的 .tingyun 归档：切到设置页并弹出导入方式选择。
        if url.isFileURL {
            ImportCenter.shared.enqueue(url)
            selectedTab = 1
            return
        }
        guard url.scheme?.lowercased() == "tingyun" else { return }

        switch url.host?.lowercased() ?? "" {
        case "import":
            // v1.4 主通道：分享内容直接编码在 URL 里（tingyun://import?d=…），不依赖 App Group 或剪贴板。
            guard let payload = SharedInbox.decodeImportURL(url) else {
                handoffNotice = "分享内容无法解析，请从 Safari 重新分享一次。"
                return
            }
            selectedTab = 0
            Task {
                let message = await InboxProcessor.shared.consumeImportPayload(payload, context: context)
                handoffNotice = message
            }

        case "inbox":
            // 扩展已写入 App Group 队列，这里立刻消费。
            selectedTab = 0
            Task {
                await InboxProcessor.shared.processPending(context: context)
            }

        default:
            // tingyun://handoff：扩展无法写入 App Group 时把内容放进了剪贴板。
            selectedTab = 0
            Task {
                let message = await InboxProcessor.shared.consumeHandoff(context: context)
                handoffNotice = message
            }
        }
    }
}
