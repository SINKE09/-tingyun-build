import SwiftUI
import SwiftData
import UIKit

struct ClipDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ClipFolder.createdAt) private var folders: [ClipFolder]
    @Query(sort: \CustomCategory.createdAt) private var categories: [CustomCategory]
    let item: ClipItem

    @State private var showFolderPicker = false
    @State private var showFilePreview = false

    @State private var titleDraft = ""
    @State private var bodyDraft = ""
    @State private var noteDraft = ""
    @State private var didLoadDrafts = false
    @State private var didDelete = false
    @State private var saveTask: Task<Void, Never>?

    @State private var showDeleteConfirm = false
    @State private var showViewer = false
    @State private var isRefreshing = false
    @State private var noticeMessage: String?
    @State private var showNotice = false

    @StateObject private var fetcher = LinkPreviewFetcher()

    var body: some View {
        ZStack {
            GlassBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if item.clipKind != .text {
                        heroSection
                    }
                    titleEditorSection

                    metaRow
                    folderRow

                    if item.clipKind == .text {
                        textEditorSection
                    }
                    if item.clipKind == .web {
                        webSection
                    }

                    noteSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 56)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                GlassToolbarButton(systemName: item.isPinned ? "pin.fill" : "pin") {
                    togglePin()
                }
                GlassToolbarButton(systemName: "trash", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
        }
        .confirmationDialog("删除这条收藏？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                deleteItem()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后无法恢复，关联的媒体或文件也会一并移除。")
        }
        .fullScreenCover(isPresented: $showViewer) {
            MediaViewer(item: item)
        }
        .fullScreenCover(isPresented: $showFilePreview) {
            ZStack(alignment: .topTrailing) {
                Color.black.ignoresSafeArea()
                QuickLookPreview(url: MediaStore.url(for: item.content))
                    .ignoresSafeArea()
                GlassCircleButton(systemName: "xmark") {
                    showFilePreview = false
                }
                .padding(14)
            }
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showFolderPicker) {
            FolderPickerView(item: item)
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(noticeMessage ?? "")
        }
        .onAppear {
            loadDraftsIfNeeded()
        }
        .onDisappear {
            if !didDelete {
                saveDraftsNow()
            }
        }
    }

    // MARK: - 顶部预览

    @ViewBuilder
    private var heroSection: some View {
        switch item.clipKind {
        case .web:
            webHero
        case .image:
            mediaHero(isVideo: false)
        case .video:
            mediaHero(isVideo: true)
        case .file:
            fileHero
        case .text:
            EmptyView()
        }
    }

    /// 任意文件（PDF、文档、压缩包等）的顶部卡片，点击用 QuickLook 预览。
    private var fileHero: some View {
        Button {
            openFilePreview()
        } label: {
            ZStack {
                if let data = item.previewImageData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .clipped()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color(red: 0.26, green: 0.22, blue: 0.40), Color(red: 0.10, green: 0.16, blue: 0.32)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        VStack(spacing: 10) {
                            Image(systemName: "doc.fill")
                                .font(.system(size: 44, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.92))
                            Text(item.fileExtensionLabel.isEmpty ? "文件" : item.fileExtensionLabel)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.85))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.14), in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 230)
                }
            }
            .frame(height: 230)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 22)
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                Text("点击预览文件")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.45), in: Capsule())
            .padding(12)
        }
    }

    private var webHero: some View {
        ZStack(alignment: .bottomLeading) {
            if let data = item.previewImageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .clipped()
            } else {
                DomainCoverView(domain: URLSupport.displayHost(for: item.linkOriginalURL ?? item.content))
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
            }

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.55)],
                startPoint: .center,
                endPoint: .bottom
            )

            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .semibold))
                Text(URLSupport.displayHost(for: item.linkOriginalURL ?? item.content))
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.35), in: Capsule())
            .padding(12)
        }
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .glassCard(cornerRadius: 22)
    }

    private func mediaHero(isVideo: Bool) -> some View {
        Button {
            showViewer = true
        } label: {
            ZStack {
                if let data = item.previewImageData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .clipped()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: isVideo
                                ? [Color(red: 0.42, green: 0.14, blue: 0.28), Color(red: 0.12, green: 0.13, blue: 0.42)]
                                : [Color(red: 0.06, green: 0.34, blue: 0.32), Color(red: 0.08, green: 0.18, blue: 0.42)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: isVideo ? "play.rectangle.fill" : "photo.fill")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.9))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 230)
                }

                if isVideo {
                    Image(systemName: "play.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Color.black.opacity(0.42), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                }
            }
            .frame(height: 230)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 22)
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                Text(isVideo ? "全屏播放" : "全屏查看")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.45), in: Capsule())
            .padding(12)
        }
    }

    // MARK: - 元信息

    private var metaRow: some View {
        HStack(spacing: 8) {
            infoChip(icon: item.clipKind.symbol, text: item.clipKind.displayName)
            infoChip(icon: "clock", text: AbsoluteDate.text(for: item.createdAt))
            if item.isPinned {
                infoChip(icon: "pin.fill", text: "已固定")
            }
            if let category = currentCategory {
                infoChip(icon: "tag.fill", text: category.name)
            }
        }
    }

    private var currentCategory: CustomCategory? {
        guard let categoryID = item.categoryID else { return nil }
        return categories.first(where: { $0.id == categoryID })
    }

    private func openFilePreview() {
        guard MediaStore.fileExists(relativePath: item.content) else {
            notify("文件不存在或已被移除。")
            return
        }
        showFilePreview = true
    }

    private var currentFolder: ClipFolder? {
        guard let folderID = item.folderID else { return nil }
        return folders.first(where: { $0.id == folderID })
    }

    private var folderRow: some View {
        Button {
            showFolderPicker = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: currentFolder == nil ? "folder.badge.plus" : "folder.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(red: 0.42, green: 0.82, blue: 0.98))
                Text(currentFolder.map { "文件夹：\($0.name)" } ?? "未归类 · 点此放入文件夹")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.38))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.8)
        )
    }

    private func infoChip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(Color.white.opacity(0.8))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.6))
    }

    // MARK: - 标题（所有类型都可直接点击修改）

    private var titleEditorSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            TextField("标题", text: $titleDraft, axis: .vertical)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .onChange(of: titleDraft) { _, _ in
                    scheduleSave()
                }

            HStack(spacing: 5) {
                Image(systemName: "pencil.tip.crop.circle")
                    .font(.system(size: 10.5, weight: .semibold))
                Text(item.clipKind == .web
                     ? "点击标题即可修改，自动保存；手动改过的标题不会被「重新抓取」覆盖"
                     : "点击标题即可修改，自动保存")
                    .font(.system(size: 10.5))
                    .lineLimit(2)
            }
            .foregroundStyle(Color.white.opacity(0.42))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.8)
        )
    }

    // MARK: - 文字编辑

    private var textEditorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextEditor(text: $bodyDraft)
                .font(.system(size: 16))
                .foregroundStyle(.white)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 220)
                .padding(10)
                .overlay(alignment: .topLeading) {
                    if bodyDraft.isEmpty {
                        Text("写下正文…")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.white.opacity(0.32))
                            .padding(.horizontal, 15)
                            .padding(.vertical, 15)
                            .allowsHitTesting(false)
                    }
                }
                .glassPanel(cornerRadius: 18)
                .onChange(of: bodyDraft) { _, _ in
                    scheduleSave()
                }

            HStack(spacing: 5) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10))
                Text("修改会自动保存")
                    .font(.system(size: 11))
            }
            .foregroundStyle(Color.white.opacity(0.45))
        }
    }

    // MARK: - 网页操作

    @ViewBuilder
    private var webSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let url = URLSupport.normalized(item.linkOriginalURL ?? item.content) {
                Link(destination: url) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 0.10, green: 0.62, blue: 0.92).opacity(0.28))
                                .frame(width: 40, height: 40)
                            Image(systemName: "safari.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("打开原网页")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                            Text(url.absoluteString)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.opacity(0.58))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.65))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .glassCard(cornerRadius: 18)
            }

            GlassProminentButton(action: {
                Task { await refreshPreview() }
            }) {
                HStack(spacing: 8) {
                    if isRefreshing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    Text(isRefreshing ? "正在重新抓取…" : "重新抓取网页预览")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
            }
            .disabled(isRefreshing)
        }
    }

    // MARK: - 备注

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "text.bubble.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(red: 0.32, green: 0.82, blue: 0.96))
                Text("备注")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("自动保存")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.4))
            }

            TextEditor(text: $noteDraft)
                .font(.system(size: 15))
                .foregroundStyle(.white)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 100)
                .padding(10)
                .overlay(alignment: .topLeading) {
                    if noteDraft.isEmpty {
                        Text("写点备注，比如为什么收藏它…")
                            .font(.system(size: 15))
                            .foregroundStyle(Color.white.opacity(0.32))
                            .padding(.horizontal, 15)
                            .padding(.vertical, 15)
                            .allowsHitTesting(false)
                    }
                }
                .glassPanel(cornerRadius: 18)
                .onChange(of: noteDraft) { _, _ in
                    scheduleSave()
                }
        }
    }

    // MARK: - 草稿与保存

    private func loadDraftsIfNeeded() {
        guard !didLoadDrafts else { return }
        titleDraft = item.title
        bodyDraft = item.clipKind == .text ? item.content : ""
        noteDraft = item.note ?? ""
        didLoadDrafts = true
    }

    private func scheduleSave() {
        guard didLoadDrafts, !didDelete else { return }
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            saveDraftsNow()
        }
    }

    private func saveDraftsNow() {
        guard didLoadDrafts, !didDelete else { return }
        var changed = false

        // 标题：所有类型都可以直接修改（文字类标题为空时按正文首行自动生成）。
        if item.clipKind == .text, titleDraft.trimmed.isEmpty {
            let body = bodyDraft.trimmed
            let autoTitle = body.isEmpty ? "未命名" : SharedInbox.autoTitle(for: body)
            if item.title != autoTitle {
                item.title = autoTitle
                changed = true
            }
        } else {
            let newTitle = titleDraft.trimmed.isEmpty ? "未命名" : titleDraft.trimmed
            if item.title != newTitle {
                item.title = newTitle
                // 记录手动修改时间：之后「重新抓取网页预览」不会再覆盖这里改过的标题。
                item.titleEditedAt = Date()
                changed = true
            }
        }

        if item.clipKind == .text, item.content != bodyDraft {
            item.content = bodyDraft
            changed = true
        }

        let trimmedNote = noteDraft.trimmed
        let newNote: String? = trimmedNote.isEmpty ? nil : noteDraft
        if item.note != newNote {
            item.note = newNote
            changed = true
        }

        if changed {
            try? context.save()
        }
    }

    // MARK: - 操作

    private func togglePin() {
        withAnimation(.snappy(duration: 0.22)) {
            item.isPinned.toggle()
        }
        try? context.save()
    }

    private func deleteItem() {
        didDelete = true
        saveTask?.cancel()
        if item.clipKind.storesFile {
            MediaStore.remove(relativePath: item.content)
        }
        context.delete(item)
        try? context.save()
        dismiss()
    }

    @MainActor
    private func refreshPreview() async {
        guard !isRefreshing else { return }
        guard let url = URLSupport.normalized(item.linkOriginalURL ?? item.content) else {
            notify("这条收藏没有有效的网页链接。")
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }

        let result = await fetcher.fetch(from: url)
        var changed = false
        // 用户手动改过标题时保留用户的标题，只更新预览图与链接。
        if item.titleEditedAt == nil, let title = result.title?.trimmed, !title.isEmpty, item.title != title {
            item.title = title
            titleDraft = title
            changed = true
        }
        if let data = result.imageData {
            item.previewImageData = data
            changed = true
        }
        if item.linkOriginalURL != url.absoluteString {
            item.linkOriginalURL = url.absoluteString
            changed = true
        }
        if item.content != url.absoluteString {
            item.content = url.absoluteString
            changed = true
        }
        if changed {
            try? context.save()
        }

        if result.imageData != nil {
            notify("网页预览已更新。")
        } else {
            notify("没有抓取到新的预览图，已保留原来的内容。可以稍后再试。")
        }
    }

    private func notify(_ message: String) {
        noticeMessage = message
        showNotice = true
    }
}
