import SwiftUI

/// 分类页里的「小文件夹」横条：全部 / 各文件夹 / 新建。
struct FolderBar: View {
    let folders: [ClipFolder]
    let selectedID: UUID?
    let totalCount: Int
    let countFor: (ClipFolder) -> Int
    let onSelect: (UUID?) -> Void
    let onCreate: () -> Void
    let onRename: (ClipFolder) -> Void
    let onDelete: (ClipFolder) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(
                    title: "全部",
                    systemImage: "square.stack.3d.up.fill",
                    count: totalCount,
                    isSelected: selectedID == nil
                ) {
                    onSelect(nil)
                }

                ForEach(folders) { folder in
                    chip(
                        title: folder.name,
                        systemImage: "folder.fill",
                        count: countFor(folder),
                        isSelected: selectedID == folder.id
                    ) {
                        onSelect(folder.id)
                    }
                    .contextMenu {
                        Button {
                            onRename(folder)
                        } label: {
                            Label("重命名", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            onDelete(folder)
                        } label: {
                            Label("删除文件夹", systemImage: "trash")
                        }
                    }
                }

                Button(action: onCreate) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text("新建文件夹")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Color.white.opacity(0.86))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background(Color.white.opacity(0.05), in: Capsule())
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(0.30), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                )
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }

    private func chip(
        title: String,
        systemImage: String,
        count: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .frame(maxWidth: 132, alignment: .leading)
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.white.opacity(isSelected ? 0.26 : 0.12), in: Capsule())
            }
            .foregroundStyle(Color.white.opacity(isSelected ? 1 : 0.82))
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(FilterChipGlass(isSelected: isSelected))
        .animation(.snappy(duration: 0.22), value: isSelected)
    }
}
