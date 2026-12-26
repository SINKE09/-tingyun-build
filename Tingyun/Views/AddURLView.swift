import SwiftUI
import SwiftData
import UIKit

struct AddURLView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// 在小文件夹里点「+」时传入：保存后自动放进该文件夹。
    var defaultFolderID: UUID? = nil
    /// 在自定义大分类里点「+」时传入：保存后归入该自定义分类。
    var defaultCategoryID: UUID? = nil

    @StateObject private var fetcher = LinkPreviewFetcher()

    @State private var urlText = ""
    @State private var titleDraft = ""
    @State private var previewData: Data?
    @State private var resolvedURL: URL?
    @State private var didFetch = false
    @State private var errorText: String?
    @State private var isSaving = false
    @State private var fetchToken = UUID()

    private var isFetching: Bool { fetcher.isLoading }
    private var isBusy: Bool { isFetching || isSaving }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        inputCard
                        previewArea
                        if let errorText {
                            errorRow(errorText)
                        }
                        saveButton
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 36)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("收藏网页")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled(isBusy)
        .onChange(of: urlText) { _, newValue in
            guard let resolved = resolvedURL else { return }
            if newValue.trimmed != resolved.absoluteString {
                resolvedURL = nil
                didFetch = false
                previewData = nil
                titleDraft = ""
                errorText = nil
            }
        }
    }

    // MARK: - 输入区

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("网页链接")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                Image(systemName: "link")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.55))
                TextField("粘贴或输入链接", text: $urlText)
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit {
                        fetchPreview()
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
            )

            Text("支持直接粘贴带链接的分享文字，会自动识别其中的网址。")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.45))

            GlassButton(action: fetchPreview) {
                HStack(spacing: 7) {
                    if isFetching {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "magnifyingglass")
                    }
                    Text(isFetching ? "正在抓取预览…" : "抓取网页预览")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .disabled(isBusy)
        }
        .padding(16)
        .glassPanel(cornerRadius: 22)
    }

    // MARK: - 预览区

    @ViewBuilder
    private var previewArea: some View {
        if didFetch, let url = resolvedURL {
            VStack(alignment: .leading, spacing: 12) {
                previewImage(for: url)
                    .frame(height: 170)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        if isFetching {
                            ProgressView()
                                .tint(.white)
                                .padding(18)
                                .background(Color.black.opacity(0.36), in: Circle())
                        }
                    }

                TextField("标题（可修改）", text: $titleDraft)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text(url.absoluteString)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .lineLimit(2)
            }
            .padding(14)
            .glassPanel(cornerRadius: 22)
        } else {
            VStack(spacing: 10) {
                if isFetching {
                    ProgressView()
                        .tint(.white)
                    Text("正在抓取网页预览…")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.6))
                } else {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.38))
                    Text("抓取后会在这里显示网页预览图")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 38)
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
            )
        }
    }

    @ViewBuilder
    private func previewImage(for url: URL) -> some View {
        if let data = previewData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 170)
                .clipped()
        } else {
            DomainCoverView(domain: URLSupport.displayHost(for: url.absoluteString))
                .frame(maxWidth: .infinity)
                .frame(height: 170)
        }
    }

    private func errorRow(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 12))
            Text(message)
                .font(.system(size: 12))
                .lineSpacing(3)
        }
        .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.38))
        .padding(.horizontal, 4)
    }

    // MARK: - 保存

    private var saveButton: some View {
        GlassProminentButton(action: save) {
            HStack(spacing: 8) {
                if isSaving {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                }
                Text(saveButtonTitle)
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .disabled(isBusy || urlText.trimmed.isEmpty)
    }

    private var saveButtonTitle: String {
        if isSaving { return "正在抓取并保存…" }
        if isFetching { return "正在抓取预览…" }
        return "保存到停云"
    }

    // MARK: - 抓取

    private func fetchPreview() {
        guard !isBusy else { return }
        guard let url = URLSupport.normalized(urlText) else {
            errorText = "请输入有效的网页链接，例如 https://apple.com"
            return
        }
        errorText = nil
        urlText = url.absoluteString
        resolvedURL = nil
        didFetch = false
        titleDraft = ""
        previewData = nil
        let token = UUID()
        fetchToken = token

        Task {
            let result = await fetcher.fetch(from: url)
            guard fetchToken == token else { return }
            resolvedURL = url
            didFetch = true
            titleDraft = result.title ?? URLSupport.displayHost(for: url.absoluteString)
            previewData = result.imageData
            if result.imageData == nil {
                errorText = "没有抓取到预览图，保存时会使用域名占位图。可以稍后重试，或直接保存。"
            }
        }
    }

    private func save() {
        guard !isBusy else { return }
        guard let url = URLSupport.normalized(urlText) else {
            errorText = "请输入有效的网页链接，例如 https://apple.com"
            return
        }
        errorText = nil
        isSaving = true
        let token = UUID()
        fetchToken = token

        Task {
            var title = titleDraft.trimmed
            var data = previewData

            if resolvedURL != url {
                urlText = url.absoluteString
                let result = await fetcher.fetch(from: url)
                guard fetchToken == token else {
                    isSaving = false
                    return
                }
                resolvedURL = url
                didFetch = true
                if let fetched = result.title?.trimmed, !fetched.isEmpty {
                    title = fetched
                }
                data = result.imageData
                previewData = data
                titleDraft = title.isEmpty ? URLSupport.displayHost(for: url.absoluteString) : title
            }

            if title.isEmpty {
                title = URLSupport.displayHost(for: url.absoluteString)
            }

            let item = ClipItem(
                kind: ClipKind.web.rawValue,
                title: title,
                content: url.absoluteString,
                previewImageData: data,
                linkOriginalURL: url.absoluteString,
                folderID: defaultFolderID,
                categoryID: defaultCategoryID
            )
            context.insert(item)
            do {
                try context.save()
                isSaving = false
                dismiss()
            } catch {
                context.delete(item)
                isSaving = false
                errorText = "保存失败：\(error.localizedDescription)"
            }
        }
    }
}
