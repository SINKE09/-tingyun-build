import SwiftUI
import SwiftData

/// 设置 → 视频与存储：压缩档位、压缩已有视频、存储概览。
struct MediaSettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [ClipItem]
    @Query private var folders: [ClipFolder]
    @Query private var categories: [CustomCategory]

    @StateObject private var optimizer = MediaOptimizer()
    @AppStorage(Preferences.videoQualityKey) private var videoQualityRaw = VideoQuality.fullHD.rawValue
    @State private var storageText = "计算中…"

    private var videoQuality: VideoQuality {
        VideoQuality(rawValue: videoQualityRaw) ?? .fullHD
    }

    private var videoItems: [ClipItem] {
        items.filter { $0.clipKind == .video }
    }

    var body: some View {
        SettingsPage {
            SettingsCard(icon: "film.fill", title: "导入视频时压缩") {
                HStack(spacing: 8) {
                    ForEach(VideoQuality.allCases) { quality in
                        OptionChip(title: quality.title, isSelected: videoQuality == quality) {
                            videoQualityRaw = quality.rawValue
                        }
                    }
                    Spacer(minLength: 0)
                }
                Text(videoQuality.detail + " 只影响之后新导入的视频，从备份恢复时保持原样；压缩失败或没有变小会自动保留原文件。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .lineSpacing(3)
            }

            SettingsCard(icon: "arrow.down.circle.fill", title: "压缩已有视频") {
                Text("已经导入的视频可以一键重新压缩为 720p：当前共 \(videoItems.count) 个视频。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .lineSpacing(2)

                if optimizer.isWorking {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            ProgressView()
                                .tint(.cyan)
                            Text(optimizer.statusText.isEmpty ? "正在压缩视频…" : optimizer.statusText)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    GlassButton(action: {
                        optimizer.optimize(videoItems: items, context: context, quality: .hd720)
                    }) {
                        Label("压缩已有视频为 720p", systemImage: "arrow.down.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                    }
                    .disabled(videoItems.isEmpty)

                    if let summary = optimizer.summary {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 11))
                            Text(summary)
                                .font(.system(size: 12))
                                .lineSpacing(2)
                        }
                        .foregroundStyle(Color.white.opacity(0.62))
                    }
                    if videoItems.isEmpty {
                        Text("还没有视频收藏。")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                }
            }

            SettingsCard(icon: "internaldrive.fill", title: "存储概览") {
                SettingsInfoRow(title: "媒体与文件占用", value: storageText)
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "全部收藏", value: "\(items.count) 条")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "网页 / 视频图片 / 文字 / 文件", value: "\(count(.web)) / \(count(.media)) / \(count(.text)) / \(fileCount())")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "自定义分类", value: "\(categories.count) 个")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "小文件夹", value: "\(folders.count) 个")
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.7)
                SettingsInfoRow(title: "已固定", value: "\(items.filter { $0.isPinned }.count) 条")
                Text("「视频图片」统计的是图片和视频；「文件」是自定义分类里导入的 PDF、文档等任意文件。以上只统计内置分类里的内容。")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.42))
                    .lineSpacing(2)
            }
        }
        .navigationTitle("视频与存储")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            refreshStorage()
        }
        .onChange(of: optimizer.summary) { _, newValue in
            if newValue != nil {
                refreshStorage()
            }
        }
    }

    private func count(_ filter: ClipFilter) -> Int {
        let base = items.filter { $0.categoryID == nil }
        if filter == .all { return base.count }
        return base.reduce(0) { $0 + (filter.matches($1.clipKind) ? 1 : 0) }
    }

    private func fileCount() -> Int {
        items.reduce(0) { $0 + ($1.clipKind == .file ? 1 : 0) }
    }

    private func refreshStorage() {
        Task {
            let bytes = await Task.detached(priority: .utility) {
                MediaStore.totalBytes()
            }.value
            storageText = MediaStore.formattedBytes(bytes)
        }
    }
}
