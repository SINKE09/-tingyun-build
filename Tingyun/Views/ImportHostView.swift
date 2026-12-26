import SwiftUI
import SwiftData

/// 全局导入宿主：挂在根视图最上层，负责
/// 1. 收到待导入文件（从文件选择器 / 「文件」App 点开 / 分享到停云）时弹出「合并 / 覆盖」浮层；
/// 2. 导入过程中显示进度浮层；
/// 3. 完成后弹出新增 / 跳过 / 失败统计，失败时给出明确错误。
struct ImportHostView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [ClipItem]
    @ObservedObject private var center = ImportCenter.shared
    @StateObject private var importer = ImportService()

    @State private var pendingURL: URL?

    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var isActive: Bool {
        pendingURL != nil || importer.isImporting
    }

    var body: some View {
        ZStack {
            if let url = pendingURL {
                ImportModeOverlay(
                    fileName: url.lastPathComponent,
                    existingCount: items.count,
                    onMerge: { startImport(url, mode: .merge) },
                    onOverwrite: { startImport(url, mode: .overwrite) },
                    onCancel: { pendingURL = nil }
                )
            } else if importer.isImporting {
                importProgressOverlay
            }
        }
        .allowsHitTesting(isActive)
        .onAppear {
            syncFromCenter()
        }
        .onChange(of: center.pendingURL) { _, _ in
            syncFromCenter()
        }
        .onChange(of: importer.result) { _, newValue in
            guard let result = newValue else { return }
            importer.clearResult()
            presentAlert(title: "导入完成", message: result.summary)
        }
        .onChange(of: importer.errorMessage) { _, newValue in
            guard let message = newValue else { return }
            importer.clearError()
            presentAlert(title: "导入失败", message: message)
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var importProgressOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .contentShape(Rectangle())

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 58, height: 58)
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.2)
                }
                Text("正在导入收藏")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                Text(importer.statusText.isEmpty ? "正在处理…" : importer.statusText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.white.opacity(0.65))
                    .lineLimit(1)
                ProgressView(value: min(max(importer.progress, 0), 1))
                    .tint(.cyan)
                    .frame(width: 200)
                Text("\(Int((min(max(importer.progress, 0), 1) * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.55))
            }
            .padding(22)
            .frame(maxWidth: 300)
            .glassPanel(cornerRadius: 26)
            .padding(.horizontal, 32)
        }
    }

    private func syncFromCenter() {
        guard pendingURL == nil, !importer.isImporting else { return }
        if let url = center.takePendingURL() {
            pendingURL = url
        }
    }

    private func startImport(_ url: URL, mode: ImportMode) {
        pendingURL = nil
        importer.startImport(from: url, mode: mode, context: context)
    }

    private func presentAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}
