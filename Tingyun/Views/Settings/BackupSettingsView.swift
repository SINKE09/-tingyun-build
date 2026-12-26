import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// 设置 → 备份导出与导入。
struct BackupSettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [ClipItem]
    @Query private var folders: [ClipFolder]
    @Query private var categories: [CustomCategory]

    @StateObject private var exporter = ExportService()
    @StateObject private var pickerPresenter = DocumentPickerPresenter()

    @State private var showShareSheet = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    var body: some View {
        SettingsPage {
            exportCard
            importCard
            tipsCard
        }
        .navigationTitle("备份导出与导入")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShareSheet) {
            if let url = exporter.exportedFileURL {
                ActivityView(items: [url])
            }
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .onChange(of: exporter.exportedFileURL) { _, newValue in
            if newValue != nil {
                showShareSheet = true
            }
        }
        .onChange(of: exporter.errorMessage) { _, newValue in
            guard let message = newValue else { return }
            exporter.clearState()
            showAlert(title: "导出失败", message: message)
        }
    }

    // MARK: - 导出

    private var exportCard: some View {
        SettingsCard(icon: "square.and.arrow.up", title: "导出备份") {
            Text("把全部收藏打包成一个 .tingyun 文件（内含 manifest.json、缩略图、媒体原文件、自定义分类和排序位置）。导出后会弹出系统分享面板，可存储到「文件」、AirDrop 或发给其他 App。")
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.6))
                .lineSpacing(3)

            if exporter.isExporting {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(.cyan)
                        Text(exporter.statusText.isEmpty ? "正在导出…" : exporter.statusText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(Int((min(max(exporter.progress, 0), 1) * 100).rounded()))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                    ProgressView(value: min(max(exporter.progress, 0), 1))
                        .tint(.cyan)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                if let exportedURL = exporter.exportedFileURL {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color(red: 0.35, green: 0.86, blue: 0.62))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("导出完成")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                            Text(exportedURL.lastPathComponent)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.opacity(0.55))
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 4)
                        Button("再次分享") {
                            showShareSheet = true
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.98))
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                GlassProminentButton(action: {
                    exporter.export(items: items, folders: folders, categories: categories)
                }) {
                    Label("导出全部收藏（.tingyun）", systemImage: "archivebox.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                }
                .disabled(items.isEmpty)

                if items.isEmpty {
                    Text("还没有收藏，先添加一条再导出吧。")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.45))
                }
            }
        }
    }

    // MARK: - 导入

    private var importCard: some View {
        SettingsCard(icon: "square.and.arrow.down", title: "导入备份") {
            Text("选择 .tingyun 归档文件后，会立刻在屏幕中央弹出「合并 / 覆盖」选择；导入时显示进度，完成后显示新增、跳过和失败的数量，文件损坏或格式不对时会给出明确提示。")
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.6))
                .lineSpacing(3)

            GlassButton(action: {
                presentArchivePicker()
            }) {
                Label("从文件导入 .tingyun", systemImage: "folder.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .disabled(exporter.isExporting)

            Text("在「文件」App 里长按 .tingyun →「分享」→「停云」，或直接点开该文件，也会进入同一套导入流程。")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.45))
                .lineSpacing(2)

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 0.7)

            GlassButton(action: {
                Task {
                    let message = await InboxProcessor.shared.consumeHandoff(context: context)
                    showAlert(title: "从剪贴板导入", message: message)
                }
            }) {
                Label("从剪贴板导入分享内容（备用）", systemImage: "doc.on.clipboard")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .disabled(exporter.isExporting)

            Text("没有 App Group 签名时，分享扩展会把内容放到剪贴板；正常分享时会自动唤起停云读取，这里用于手动补导。")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.45))
                .lineSpacing(2)
        }
    }

    // MARK: - 小提示

    private var tipsCard: some View {
        SettingsCard(icon: "lightbulb.fill", title: "关于备份") {
            tipRow(icon: "externaldrive.fill", text: "导出的归档保存在「文件」App →「我的 iPhone」→「停云」→「Exports」，最多保留最近 5 份。")
            tipRow(icon: "arrow.triangle.2.circlepath", text: "合并导入会按 ID 去重，已存在的收藏自动跳过；覆盖导入会先清空当前收藏、文件夹和自定义分类再导入。")
            tipRow(icon: "doc.badge.plus", text: "自定义分类里导入的文件（PDF、文档、压缩包等）也会一起打包进备份，并在导入时恢复到沙盒。")
            tipRow(icon: "lock.shield.fill", text: "归档文件只保存在你选择的位置，停云不会上传任何备份。")
        }
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(red: 0.32, green: 0.82, blue: 0.96))
                .frame(width: 18, height: 18)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.68))
                .lineSpacing(3)
            Spacer(minLength: 0)
        }
    }

    // MARK: - 逻辑

    private func presentArchivePicker() {
        pickerPresenter.present(
            // 同时接受 .data 兜底：即使系统没把 .tingyun 识别成自定义类型，文件也不会变灰选不了；
            // 选错文件时由导入服务给出明确的格式错误提示。
            contentTypes: [.tingyunArchive, .zip, .data],
            onPick: { urls in
                guard let url = urls.first else { return }
                // 交给全局导入浮层处理：弹出合并/覆盖选择、进度与结果统计。
                ImportCenter.shared.enqueue(url)
            },
            onCancel: {}
        )
    }

    private func showAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}
