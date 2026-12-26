import SwiftUI
import SwiftData

struct AddTextView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// 在小文件夹里点「+」时传入：保存后自动放进该文件夹。
    var defaultFolderID: UUID? = nil
    /// 在自定义大分类里点「+」时传入：保存后归入该自定义分类。
    var defaultCategoryID: UUID? = nil

    @State private var titleText = ""
    @State private var bodyText = ""
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case body
    }

    private var canSave: Bool {
        !titleText.trimmed.isEmpty || !bodyText.trimmed.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()

                VStack(alignment: .leading, spacing: 14) {
                    TextField("标题（可留空）", text: $titleText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .focused($focusedField, equals: .title)
                        .submitLabel(.next)
                        .onSubmit {
                            focusedField = .body
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
                        )

                    TextEditor(text: $bodyText)
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                        .scrollContentBackground(.hidden)
                        .focused($focusedField, equals: .body)
                        .frame(minHeight: 260, maxHeight: .infinity)
                        .padding(10)
                        .overlay(alignment: .topLeading) {
                            if bodyText.isEmpty {
                                Text("写下此刻的想法…")
                                    .font(.system(size: 16))
                                    .foregroundStyle(Color.white.opacity(0.32))
                                    .padding(.horizontal, 15)
                                    .padding(.vertical, 15)
                                    .allowsHitTesting(false)
                            }
                        }
                        .glassPanel(cornerRadius: 20)

                    Text("保存后可以在详情页随时修改标题和正文，修改会自动保存。")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .navigationTitle("新建文字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    GlassProminentToolbarButton(title: "保存") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            focusedField = .body
        }
    }

    private func save() {
        guard canSave else { return }
        let title = titleText.trimmed
        let body = bodyText.trimmed
        let finalTitle = title.isEmpty ? SharedInbox.autoTitle(for: body) : title
        let item = ClipItem(
            kind: ClipKind.text.rawValue,
            title: finalTitle,
            content: bodyText,
            folderID: defaultFolderID,
            categoryID: defaultCategoryID
        )
        context.insert(item)
        try? context.save()
        dismiss()
    }
}
