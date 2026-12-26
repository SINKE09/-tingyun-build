import SwiftUI
import SwiftData

/// 把多选中的一批收藏一起放进 / 移出某个小文件夹。所有条目必须属于同一个分类范围。
struct BatchFolderPickerView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ClipFolder.createdAt) private var folders: [ClipFolder]
    @Query private var allItems: [ClipItem]
    let items: [ClipItem]

    @State private var showNameAlert = false
    @State private var nameDraft = ""
    @State private var errorText: String?

    private var scope: FolderScope? { items.first?.clipKind.folderScope }

    private var candidates: [ClipFolder] {
        guard let scope else { return [] }
        return folders.filter { $0.kindRaw == scope.rawValue }
    }

    /// 选中条目当前共同所在的文件夹；不一致时为 nil。
    private var commonFolderID: UUID? {
        let ids = Set(items.map { $0.folderID })
        guard ids.count == 1 else { return nil }
        return items.first?.folderID
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header

                        VStack(spacing: 8) {
                            optionRow(
                                title: "不归类",
                                subtitle: "移出文件夹，仍保留在「\(scope?.title ?? "全部")」分类中",
                                systemImage: "tray",
                                isSelected: commonFolderID == nil
                            ) {
                                assign(nil)
                            }

                            ForEach(candidates) { folder in
                                optionRow(
                                    title: folder.name,
                                    subtitle: "\(count(of: folder)) 条收藏",
                                    systemImage: "folder.fill",
                                    isSelected: commonFolderID == folder.id
                                ) {
                                    assign(folder.id)
                                }
                            }

                            Button {
                                errorText = nil
                                nameDraft = ""
                                showNameAlert = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "folder.badge.plus")
                                        .font(.system(size: 13, weight: .semibold))
                                    Text("新建文件夹并移入…")
                                        .font(.system(size: 14, weight: .semibold))
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(Color(red: 0.42, green: 0.84, blue: 0.99))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.26), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            )
                        }

                        if let errorText {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.system(size: 12))
                                Text(errorText)
                                    .font(.system(size: 12))
                            }
                            .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.38))
                            .padding(.horizontal, 4)
                        }

                        Text("文件夹按大分类分别管理：「\(scope?.title ?? "")」分类下新建的文件夹只会出现在这个分类里。")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .lineSpacing(3)
                            .padding(.horizontal, 4)
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("批量移动到文件夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .alert("新建文件夹", isPresented: $showNameAlert) {
            TextField("文件夹名称", text: $nameDraft)
            Button("取消", role: .cancel) {}
            Button("创建并移入") {
                createAndAssign()
            }
        } message: {
            Text("新文件夹会创建在「\(scope?.title ?? "")」分类下，并把这 \(items.count) 条收藏一起放进去。")
        }
    }

    // MARK: - 子视图

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                Image(systemName: "checklist")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text("已选 \(items.count) 条收藏")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(currentFolderName.map { "当前：\($0)" } ?? "当前：未归类或分属不同文件夹")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .glassPanel(cornerRadius: 18)
    }

    private var currentFolderName: String? {
        guard let id = commonFolderID else { return nil }
        return folders.first(where: { $0.id == id })?.name
    }

    private func optionRow(
        title: String,
        subtitle: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? Color(red: 0.42, green: 0.84, blue: 0.99) : Color.white.opacity(0.7))
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.5))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(red: 0.36, green: 0.82, blue: 0.98))
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(isSelected ? 0.11 : 0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelected ? Color(red: 0.36, green: 0.82, blue: 0.98).opacity(0.55) : Color.white.opacity(0.06), lineWidth: 0.8)
        )
    }

    // MARK: - 逻辑

    private func count(of folder: ClipFolder) -> Int {
        allItems.reduce(0) { $0 + ($1.folderID == folder.id ? 1 : 0) }
    }

    private func assign(_ folderID: UUID?) {
        for item in items {
            item.folderID = folderID
        }
        try? context.save()
        dismiss()
    }

    private func createAndAssign() {
        guard let scope else { return }
        let name = nameDraft.trimmed
        guard !name.isEmpty else {
            errorText = "文件夹名称不能为空。"
            return
        }
        if candidates.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            errorText = "已存在同名文件夹「\(name)」，直接点选它即可。"
            return
        }
        let folder = ClipFolder(name: name, kindRaw: scope.rawValue)
        context.insert(folder)
        for item in items {
            item.folderID = folder.id
        }
        try? context.save()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            dismiss()
        }
    }
}
