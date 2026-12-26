import SwiftUI

/// 顶部大分类芯片栏：内置「全部 / 网页 / 视频图片 / 文字」+ 用户自定义分类 + 「新建分类」。
struct FilterBar: View {
    let selected: ClipFilter
    let selectedCategoryID: UUID?
    let count: (ClipFilter) -> Int
    let categories: [CustomCategory]
    let categoryCount: (CustomCategory) -> Int
    let onSelect: (ClipFilter) -> Void
    let onSelectCategory: (UUID) -> Void
    let onCreateCategory: () -> Void
    let onRenameCategory: (CustomCategory) -> Void
    let onDeleteCategory: (CustomCategory) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 6) {
                    chips
                }
            } else {
                chips
            }
        }
        .scrollClipDisabled()
    }

    private var chips: some View {
        HStack(spacing: 8) {
            ForEach(ClipFilter.allCases) { filter in
                FilterChip(
                    filter: filter,
                    count: count(filter),
                    isSelected: selectedCategoryID == nil && selected == filter
                ) {
                    onSelect(filter)
                }
            }

            ForEach(categories) { category in
                categoryChip(category)
            }

            createCategoryChip
        }
        .padding(.vertical, 2)
    }

    private func categoryChip(_ category: CustomCategory) -> some View {
        let isSelected = selectedCategoryID == category.id
        return Button {
            onSelectCategory(category.id)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "tag.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text(category.name)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text("\(categoryCount(category))")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(isSelected ? 0.28 : 0.13), in: Capsule())
            }
            .foregroundStyle(Color.white.opacity(isSelected ? 1 : 0.84))
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(FilterChipGlass(isSelected: isSelected))
        .contextMenu {
            Button {
                onRenameCategory(category)
            } label: {
                Label("重命名分类", systemImage: "pencil")
            }
            Button(role: .destructive) {
                onDeleteCategory(category)
            } label: {
                Label("删除分类", systemImage: "trash")
            }
        }
        .animation(.snappy(duration: 0.22), value: isSelected)
    }

    private var createCategoryChip: some View {
        Button(action: onCreateCategory) {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                Text("新建分类")
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(Color.white.opacity(0.86))
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(
            Capsule().strokeBorder(Color.white.opacity(0.30), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }
}

struct FilterChip: View {
    let filter: ClipFilter
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(filter.title)
                    .font(.system(size: 14, weight: .semibold))
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(isSelected ? 0.28 : 0.13), in: Capsule())
            }
            .foregroundStyle(Color.white.opacity(isSelected ? 1 : 0.84))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(FilterChipGlass(isSelected: isSelected))
        .animation(.snappy(duration: 0.22), value: isSelected)
    }
}

struct FilterChipGlass: ViewModifier {
    let isSelected: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if isSelected {
                content.glassEffect(
                    .regular.tint(Color(red: 0.10, green: 0.64, blue: 0.92).opacity(0.62)).interactive(),
                    in: Capsule()
                )
            } else {
                content.glassEffect(.regular.interactive(), in: Capsule())
            }
        } else {
            content
                .background(
                    isSelected ? Color(red: 0.10, green: 0.58, blue: 0.88).opacity(0.78) : Color.white.opacity(0.08),
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(isSelected ? 0.36 : 0.12), lineWidth: 0.8)
                )
        }
    }
}
