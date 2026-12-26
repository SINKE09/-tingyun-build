import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ClipItem.createdAt, order: .reverse) private var items: [ClipItem]
    @Query(sort: \ClipFolder.createdAt) private var folders: [ClipFolder]
    @Query(sort: \CustomCategory.createdAt) private var categories: [CustomCategory]

    @AppStorage(Preferences.homeLayoutKey) private var homeLayoutRaw = HomeLayoutStyle.grid.rawValue
    @AppStorage(Preferences.webTapOpensLinkKey) private var webTapOpensLink = false

    @StateObject private var dragState = ClipDragState()
    @State private var detailTarget: ClipItem?
    @State private var showDetailView = false

    @State private var filter: ClipFilter = .all
    @State private var selectedCategoryID: UUID?
    @State private var selectedFolderID: UUID?
    @State private var searchText = ""
    @State private var didApplyLaunchTarget = false

    // 整理模式（拖动排序 / 多选）
    @State private var isEditing = false
    @State private var editSelection: Set<UUID> = []
    @State private var batchMoveItems: [ClipItem] = []
    @State private var showBatchMoveSheet = false
    @State private var showBatchDeleteConfirm = false

    @State private var showAddURL = false
    @State private var showAddText = false
    @State private var showPhotoPicker = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var isImportingMedia = false
    @State private var mediaProgressText: String?
    @StateObject private var pickerPresenter = DocumentPickerPresenter()

    @State private var noticeMessage = ""
    @State private var showNotice = false

    // 小文件夹管理
    @State private var showFolderNameAlert = false
    @State private var folderNameDraft = ""
    @State private var folderBeingRenamed: ClipFolder?
    @State private var folderPendingDelete: ClipFolder?
    @State private var showFolderDeleteConfirm = false

    // 自定义大分类管理
    @State private var showCategoryNameAlert = false
    @State private var categoryNameDraft = ""
    @State private var categoryBeingRenamed: CustomCategory?
    @State private var categoryPendingDelete: CustomCategory?
    @State private var showCategoryDeleteConfirm = false

    // 卡片长按操作
    @State private var moveTarget: ClipItem?
    @State private var deleteTarget: ClipItem?
    @State private var showDeleteConfirm = false

    private let columns = [
        GridItem(.flexible(), spacing: 12, alignment: .top),
        GridItem(.flexible(), spacing: 12, alignment: .top)
    ]

    private var layoutStyle: HomeLayoutStyle {
        HomeLayoutStyle(rawValue: homeLayoutRaw) ?? .grid
    }

    private static let titleDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter
    }()

    var body: some View {
        dialogsContent
            .navigationTitle("停云")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isEditing ? "完成" : "整理") {
                        toggleEditing()
                    }
                    .font(.system(size: 15, weight: .semibold))
                }
            }
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: "搜索标题、正文、备注"
            )
            .navigationDestination(isPresented: $showDetailView) {
                if let target = detailTarget {
                    ClipDetailView(item: target)
                }
            }
            .onAppear {
                applyLaunchTargetIfNeeded()
            }
    }

    // MARK: - 主体（拆成多段，避免单个表达式过大导致编译器类型检查超时）

    private var mainContent: some View {
        ZStack(alignment: .bottomTrailing) {
            GlassBackground()

            if isEditing {
                editModeContent
            } else {
                browseContent
            }

            if !isEditing {
                addMenu
                    .padding(.trailing, 22)
                    .padding(.bottom, 20)
            }

            if isImportingMedia {
                importingBanner
            }
        }
    }

    private var importingBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(.white)
            Text(mediaProgressText ?? "正在导入媒体…")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassCapsuleBackground()
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.bottom, 96)
    }

    private var dialogsContent: some View {
        sheetsContent
            .alert("提示", isPresented: $showNotice) {
                Button("好", role: .cancel) {}
            } message: {
                Text(noticeMessage)
            }
            .alert(folderNameAlertTitle, isPresented: $showFolderNameAlert) {
                folderNameAlertActions
            } message: {
                folderNameAlertMessage
            }
            .alert(categoryNameAlertTitle, isPresented: $showCategoryNameAlert) {
                categoryNameAlertActions
            } message: {
                categoryNameAlertMessage
            }
    }

    private var sheetsContent: some View {
        confirmsContent
            .sheet(isPresented: $showAddURL) {
                AddURLView(defaultFolderID: defaultFolderForNewItem, defaultCategoryID: selectedCategoryID)
            }
            .sheet(isPresented: $showAddText) {
                AddTextView(defaultFolderID: defaultFolderForNewItem, defaultCategoryID: selectedCategoryID)
            }
            .sheet(item: $moveTarget) { item in
                FolderPickerView(item: item)
            }
            .sheet(isPresented: $showBatchMoveSheet) {
                BatchFolderPickerView(items: batchMoveItems)
            }
            .photosPicker(
                isPresented: $showPhotoPicker,
                selection: $photoSelection,
                maxSelectionCount: 5,
                matching: .any(of: [.images, .videos])
            )
            .onChange(of: photoSelection) { _, newValue in
                if !newValue.isEmpty {
                    importPhotos(newValue)
                }
            }
    }

    private var confirmsContent: some View {
        mainContent
            .confirmationDialog(
                folderDeleteTitle,
                isPresented: $showFolderDeleteConfirm,
                titleVisibility: .visible,
                presenting: folderPendingDelete
            ) { folder in
                Button("删除文件夹", role: .destructive) {
                    deleteFolder(folder)
                }
                Button("取消", role: .cancel) {}
            } message: { folder in
                Text(folderDeleteMessage(folder))
            }
            .confirmationDialog(
                categoryDeleteTitle,
                isPresented: $showCategoryDeleteConfirm,
                titleVisibility: .visible,
                presenting: categoryPendingDelete
            ) { category in
                Button("删除分类", role: .destructive) {
                    deleteCategory(category)
                }
                Button("取消", role: .cancel) {}
            } message: { category in
                Text(categoryDeleteMessage(category))
            }
            .confirmationDialog(
                "删除这条收藏？",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible,
                presenting: deleteTarget
            ) { item in
                Button("删除", role: .destructive) {
                    deleteItem(item)
                }
                Button("取消", role: .cancel) {}
            } message: { item in
                Text(deleteMessage(for: item))
            }
            .confirmationDialog(
                batchDeleteTitle,
                isPresented: $showBatchDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(batchDeleteButtonTitle, role: .destructive) {
                    batchDelete()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后无法恢复，所选收藏关联的媒体或文件也会一并移除。")
            }
    }

    // MARK: - 弹窗标题 / 文案 / 按钮（预计算，降低类型推断负担）

    private var folderNameAlertTitle: String {
        folderBeingRenamed == nil ? "新建文件夹" : "重命名文件夹"
    }

    private var folderNameAlertMessage: Text {
        if folderBeingRenamed == nil {
            return Text("文件夹只对「\(filter.title)」分类生效，最多一层。")
        }
        return Text("输入新的文件夹名称。")
    }

    @ViewBuilder
    private var folderNameAlertActions: some View {
        TextField("文件夹名称", text: $folderNameDraft)
        Button("取消", role: .cancel) {
            folderBeingRenamed = nil
        }
        Button(folderBeingRenamed == nil ? "创建" : "保存") {
            commitFolderName()
        }
    }

    private var categoryNameAlertTitle: String {
        categoryBeingRenamed == nil ? "新建大分类" : "重命名大分类"
    }

    private var categoryNameAlertMessage: Text {
        if categoryBeingRenamed == nil {
            return Text("自定义大分类会出现在顶部芯片栏，可以往里导入任意类型的文件，也可以收录网页、文字、图片和视频。")
        }
        return Text("输入新的大分类名称。")
    }

    @ViewBuilder
    private var categoryNameAlertActions: some View {
        TextField("分类名称", text: $categoryNameDraft)
        Button("取消", role: .cancel) {
            categoryBeingRenamed = nil
        }
        Button(categoryBeingRenamed == nil ? "创建" : "保存") {
            commitCategoryName()
        }
    }

    private var folderDeleteTitle: String {
        "删除文件夹「\(folderPendingDelete?.name ?? "")」？"
    }

    private func folderDeleteMessage(_ folder: ClipFolder) -> String {
        "文件夹里的 \(folderCount(folder)) 条收藏不会被删除，只会变为未归类。"
    }

    private var categoryDeleteTitle: String {
        "删除自定义分类「\(categoryPendingDelete?.name ?? "")」？"
    }

    private func categoryDeleteMessage(_ category: CustomCategory) -> String {
        "分类里的 \(categoryItemCount(category)) 条收藏不会被删除，会回到内置分类（按内容类型重新归类）。"
    }

    private func deleteMessage(for item: ClipItem) -> String {
        if item.clipKind.storesFile {
            return "「\(item.title)」删除后无法恢复，关联的媒体或文件也会一并移除。"
        }
        return "「\(item.title)」删除后无法恢复。"
    }

    private var batchDeleteTitle: String {
        "删除选中的 \(editSelection.count) 条收藏？"
    }

    private var batchDeleteButtonTitle: String {
        "删除 \(editSelection.count) 项"
    }

    // MARK: - 浏览模式

    private var browseContent: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                filterBar

                if selectedCategoryID == nil, let scope = filter.folderScope {
                    folderBar(for: scope)
                }

                listContent
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
    }

    private var filterBar: some View {
        FilterBar(
            selected: filter,
            selectedCategoryID: selectedCategoryID,
            count: { count(for: $0) },
            categories: categories,
            categoryCount: { categoryItemCount($0) },
            onSelect: { newFilter in
                withAnimation(.snappy(duration: 0.25)) {
                    selectedCategoryID = nil
                    filter = newFilter
                    selectedFolderID = nil
                    editSelection = []
                }
            },
            onSelectCategory: { id in
                withAnimation(.snappy(duration: 0.25)) {
                    selectedCategoryID = id
                    selectedFolderID = nil
                    editSelection = []
                }
            },
            onCreateCategory: { beginCreateCategory() },
            onRenameCategory: { beginRenameCategory($0) },
            onDeleteCategory: { category in
                categoryPendingDelete = category
                showCategoryDeleteConfirm = true
            }
        )
    }

    private func folderBar(for scope: FolderScope) -> some View {
        FolderBar(
            folders: folders(for: scope),
            selectedID: selectedFolderID,
            totalCount: items.reduce(0) { $0 + (($1.categoryID == nil && filter.matches($1.clipKind)) ? 1 : 0) },
            countFor: { folderCount($0) },
            onSelect: { folderID in
                withAnimation(.snappy(duration: 0.22)) {
                    selectedFolderID = folderID
                    editSelection = []
                }
            },
            onCreate: { beginCreateFolder() },
            onRename: { beginRename($0) },
            onDelete: { folder in
                folderPendingDelete = folder
                showFolderDeleteConfirm = true
            }
        )
    }

    // MARK: - 列表内容（大图卡片 / 简洁列表）

    @ViewBuilder
    private var listContent: some View {
        if visibleItems.isEmpty {
            emptyState
                .padding(.top, 6)
        } else if layoutStyle == .list {
            LazyVStack(spacing: 8) {
                ForEach(visibleItems) { item in
                    clipCell(for: item) {
                        ClipListRow(item: item)
                    }
                    .opacity(dragState.draggingID == item.id ? 0.35 : 1)
                    .scaleEffect(dragState.draggingID == item.id ? 0.97 : 1)
                }
            }
            .padding(.top, 2)
            .animation(.snappy(duration: 0.2), value: dragState.draggingID)
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(visibleItems) { item in
                    clipCell(for: item) {
                        ClipCardView(item: item, folderName: folderName(for: item))
                    }
                    .opacity(dragState.draggingID == item.id ? 0.35 : 1)
                    .scaleEffect(dragState.draggingID == item.id ? 0.96 : 1)
                }
            }
            .padding(.top, 2)
            .animation(.snappy(duration: 0.2), value: dragState.draggingID)
        }
    }

    /// 单个收藏单元格：
    /// - 打开「网页点击直接打开链接」时，点网页收藏直接跳转浏览器，长按菜单可进详情编辑；
    /// - 其余情况点击进入详情页；
    /// - 无论哪种情况，长按后拖动都能直接调整顺序（无需进入整理模式）。
    @ViewBuilder
    private func clipCell<Content: View>(for item: ClipItem, @ViewBuilder content: @escaping () -> Content) -> some View {
        Group {
            if webTapOpensLink && item.clipKind == .web {
                Button {
                    openWebItem(item)
                } label: {
                    content()
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink {
                    ClipDetailView(item: item)
                } label: {
                    content()
                }
                .buttonStyle(.plain)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onDrag {
            beginDrag(item)
            return NSItemProvider(object: item.id.uuidString as NSString)
        }
        .onDrop(of: [UTType.text], delegate: makeDropDelegate(for: item))
        .contextMenu { itemMenu(for: item) }
    }

    private func makeDropDelegate(for item: ClipItem) -> ClipDropDelegate {
        ClipDropDelegate(
            targetID: item.id,
            state: dragState,
            onReorder: { applyDragOrder() },
            onFinish: { dragState.end() }
        )
    }

    // MARK: - 直接拖动排序

    private func beginDrag(_ item: ClipItem) {
        dragState.begin(dragging: item.id, visibleItems: visibleItems)
    }

    /// 按拖动后的顺序把可见条目的 sortIndex 依次写为 0…n-1 并保存。
    private func applyDragOrder() {
        var map: [UUID: ClipItem] = [:]
        for item in items {
            map[item.id] = item
        }
        var changed = false
        for (index, id) in dragState.order.enumerated() {
            guard let item = map[id] else { continue }
            if item.sortIndex != index {
                item.sortIndex = index
                changed = true
            }
        }
        if changed {
            try? context.save()
        }
    }

    // MARK: - 打开网页 / 详情

    private func openWebItem(_ item: ClipItem) {
        guard let url = URLSupport.normalized(item.linkOriginalURL ?? item.content) else {
            notify("这条收藏没有有效的网页链接。")
            return
        }
        UIApplication.shared.open(url)
    }

    private func openDetail(_ item: ClipItem) {
        detailTarget = item
        showDetailView = true
    }

    @ViewBuilder
    private func itemMenu(for item: ClipItem) -> some View {
        if item.clipKind == .web {
            Button {
                openWebItem(item)
            } label: {
                Label("打开原网页", systemImage: "safari")
            }
        }
        Button {
            openDetail(item)
        } label: {
            Label(item.clipKind == .text ? "打开详情编辑" : "查看详情与编辑", systemImage: "square.and.pencil")
        }
        Divider()
        Button {
            togglePin(item)
        } label: {
            Label(item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.slash" : "pin")
        }
        Button {
            moveTarget = item
        } label: {
            Label("移动到文件夹…", systemImage: "folder")
        }
        Button {
            beginEditing(selecting: item)
        } label: {
            Label("多选与批量操作", systemImage: "checkmark.circle")
        }
        Divider()
        Button(role: .destructive) {
            deleteTarget = item
            showDeleteConfirm = true
        } label: {
            Label("删除", systemImage: "trash")
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        let query = searchText.trimmed
        if !query.isEmpty {
            EmptyStateView(
                context: .search(query),
                onAddURL: { showAddURL = true },
                onAddText: { showAddText = true },
                onAddMedia: { showPhotoPicker = true }
            )
        } else if let cid = selectedCategoryID {
            EmptyStateView(
                context: .customCategory(categoryName(for: cid)),
                onAddURL: { showAddURL = true },
                onAddText: { showAddText = true },
                onAddMedia: { showPhotoPicker = true },
                onImportFile: { presentAnyFilePicker() }
            )
        } else if let scope = filter.folderScope, selectedFolderID != nil {
            EmptyStateView(
                context: .folder(scope),
                onAddURL: { showAddURL = true },
                onAddText: { showAddText = true },
                onAddMedia: { showPhotoPicker = true }
            )
        } else if items.isEmpty && filter == .all {
            EmptyStateView(
                context: .firstRun,
                onAddURL: { showAddURL = true },
                onAddText: { showAddText = true },
                onAddMedia: { showPhotoPicker = true }
            )
        } else {
            EmptyStateView(
                context: .category(filter),
                onAddURL: { showAddURL = true },
                onAddText: { showAddText = true },
                onAddMedia: { showPhotoPicker = true }
            )
        }
    }

    // MARK: - 整理模式（拖动排序 + 多选）

    private var editModeContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                filterBar
                if selectedCategoryID == nil, let scope = filter.folderScope {
                    folderBar(for: scope)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            HStack(spacing: 6) {
                Image(systemName: "hand.draw.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text("主页里长按卡片即可直接拖动排序；整理模式用于点选左侧圆圈多选，再批量置顶、移动或删除。置顶的收藏始终排在最前。")
                    .font(.system(size: 11))
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.white.opacity(0.5))
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 4)

            if visibleItems.isEmpty {
                Spacer()
                Text("当前范围内没有可整理的收藏")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white.opacity(0.5))
                Spacer()
            } else {
                List(selection: $editSelection) {
                    ForEach(visibleItems) { item in
                        ClipEditRow(item: item)
                            .tag(item.id)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                    }
                    .onMove(perform: moveItems)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
            }

            editActionBar
        }
    }

    private var editActionBar: some View {
        VStack(spacing: 8) {
            if editSelection.isEmpty {
                Text("点选收藏即可多选，选中后可批量置顶、移动或删除。")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                HStack(spacing: 8) {
                    Text("已选 \(editSelection.count) 项")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    batchButton("置顶", icon: "pin.fill") { batchSetPinned(true) }
                    batchButton("取消置顶", icon: "pin.slash") { batchSetPinned(false) }
                    batchButton("移动", icon: "folder.fill") { batchMove() }
                    batchButton("删除", icon: "trash.fill", destructive: true) {
                        showBatchDeleteConfirm = true
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassPanel(cornerRadius: 20)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private func batchButton(_ title: String, icon: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(destructive ? Color(red: 1.0, green: 0.56, blue: 0.52) : Color.white.opacity(0.92))
            .frame(width: 58)
            .padding(.vertical, 8)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 数据

    private var visibleItems: [ClipItem] {
        var result: [ClipItem]
        if let cid = selectedCategoryID {
            result = items.filter { $0.categoryID == cid }
        } else {
            result = items.filter { $0.categoryID == nil && filter.matches($0.clipKind) }
            if let scope = filter.folderScope, let folderID = selectedFolderID {
                let validFolder = folders.contains { $0.id == folderID && $0.kindRaw == scope.rawValue }
                if validFolder {
                    result = result.filter { $0.folderID == folderID }
                }
            }
        }

        let query = searchText.trimmed
        if !query.isEmpty {
            result = result.filter { item in
                item.title.localizedCaseInsensitiveContains(query)
                    || item.content.localizedCaseInsensitiveContains(query)
                    || (item.note ?? "").localizedCaseInsensitiveContains(query)
                    || (item.linkOriginalURL ?? "").localizedCaseInsensitiveContains(query)
            }
        }

        return result.sorted(by: Self.sortItems)
    }

    /// 置顶优先；其次按手动拖动的位置（sortIndex 越小越靠前）；最后按创建时间倒序。
    private static func sortItems(_ lhs: ClipItem, _ rhs: ClipItem) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
        switch (lhs.sortIndex, rhs.sortIndex) {
        case let (l?, r?) where l != r:
            return l < r
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            break
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt > rhs.createdAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func count(for filter: ClipFilter) -> Int {
        let base = items.filter { $0.categoryID == nil }
        if filter == .all { return base.count }
        return base.reduce(0) { partial, item in
            partial + (filter.matches(item.clipKind) ? 1 : 0)
        }
    }

    private func categoryItemCount(_ category: CustomCategory) -> Int {
        items.reduce(0) { $0 + ($1.categoryID == category.id ? 1 : 0) }
    }

    private func categoryName(for id: UUID) -> String {
        categories.first(where: { $0.id == id })?.name ?? "自定义分类"
    }

    private func folders(for scope: FolderScope) -> [ClipFolder] {
        folders.filter { $0.kindRaw == scope.rawValue }
    }

    private func folderCount(_ folder: ClipFolder) -> Int {
        items.reduce(0) { $0 + ($1.folderID == folder.id ? 1 : 0) }
    }

    private func folderName(for item: ClipItem) -> String? {
        guard let folderID = item.folderID else { return nil }
        return folders.first(where: { $0.id == folderID })?.name
    }

    /// 当前正停留在某个小文件夹里时，新添加的同分类收藏会自动放进这个文件夹。
    private var defaultFolderForNewItem: UUID? {
        guard selectedCategoryID == nil else { return nil }
        guard let scope = filter.folderScope, let folderID = selectedFolderID else { return nil }
        guard folders.contains(where: { $0.id == folderID && $0.kindRaw == scope.rawValue }) else { return nil }
        return folderID
    }

    private func applyLaunchTargetIfNeeded() {
        guard !didApplyLaunchTarget else { return }
        didApplyLaunchTarget = true
        let raw = LaunchTarget.currentRaw
        if let cid = LaunchTarget.customID(from: raw) {
            if categories.contains(where: { $0.id == cid }) {
                selectedCategoryID = cid
                filter = .all
            } else {
                selectedCategoryID = nil
                filter = .all
            }
        } else if let target = ClipFilter(rawValue: raw) {
            selectedCategoryID = nil
            filter = target
        } else {
            selectedCategoryID = nil
            filter = .all
        }
    }

    // MARK: - 添加按钮（按当前分类 / 自定义分类显示可用操作）

    private var addMenu: some View {
        Menu {
            addMenuContent
        } label: {
            addIcon
        }
        .disabled(isImportingMedia)
    }

    @ViewBuilder
    private var addIcon: some View {
        if #available(iOS 26.0, *) {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .contentShape(Circle())
                .glassEffect(
                    .regular.tint(Color(red: 0.10, green: 0.62, blue: 0.92).opacity(0.68)).interactive(),
                    in: Circle()
                )
        } else {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.68, blue: 0.95),
                            Color(red: 0.36, green: 0.36, blue: 0.95)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Circle()
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8))
                .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
                .contentShape(Circle())
        }
    }

    @ViewBuilder
    private var addMenuContent: some View {
        if selectedCategoryID != nil {
            Button {
                presentAnyFilePicker()
            } label: {
                Label("导入文件（任意类型）", systemImage: "doc.badge.plus")
            }
            Divider()
            Button {
                showAddURL = true
            } label: {
                Label("收藏网页链接", systemImage: "link")
            }
            Button {
                showAddText = true
            } label: {
                Label("写一条文字", systemImage: "text.alignleft")
            }
            Divider()
            Button {
                showPhotoPicker = true
            } label: {
                Label("从相册选图片 / 视频", systemImage: "photo.on.rectangle.angled")
            }
            Button {
                presentMediaFilePicker()
            } label: {
                Label("从文件导入媒体", systemImage: "folder")
            }
        } else {
            if filter == .all || filter == .web {
                Button {
                    showAddURL = true
                } label: {
                    Label("收藏网页链接", systemImage: "link")
                }
            }
            if filter == .all || filter == .text {
                Button {
                    showAddText = true
                } label: {
                    Label("写一条文字", systemImage: "text.alignleft")
                }
            }
            if filter == .all || filter == .media {
                if filter == .all {
                    Divider()
                }
                Button {
                    showPhotoPicker = true
                } label: {
                    Label("从相册选图片 / 视频", systemImage: "photo.on.rectangle.angled")
                }
                Button {
                    presentMediaFilePicker()
                } label: {
                    Label("从文件导入媒体", systemImage: "folder")
                }
            }
        }
    }

    // MARK: - 自定义大分类操作

    private func beginCreateCategory() {
        categoryBeingRenamed = nil
        categoryNameDraft = ""
        showCategoryNameAlert = true
    }

    private func beginRenameCategory(_ category: CustomCategory) {
        categoryBeingRenamed = category
        categoryNameDraft = category.name
        showCategoryNameAlert = true
    }

    private func commitCategoryName() {
        let name = categoryNameDraft.trimmed
        let renaming = categoryBeingRenamed
        categoryBeingRenamed = nil

        guard !name.isEmpty else {
            notify("分类名称不能为空。", delay: 0.45)
            return
        }
        let reserved = ["全部", "网页", "视频图片", "文字"]
        if reserved.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            notify("「\(name)」是内置分类名称，请换一个名字。", delay: 0.45)
            return
        }

        if let category = renaming {
            let duplicate = categories.contains {
                $0.id != category.id && $0.name.caseInsensitiveCompare(name) == .orderedSame
            }
            guard !duplicate else {
                notify("已存在同名分类「\(name)」。", delay: 0.45)
                return
            }
            category.name = name
            try? context.save()
        } else {
            let duplicate = categories.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
            guard !duplicate else {
                notify("已存在同名分类「\(name)」。", delay: 0.45)
                return
            }
            let category = CustomCategory(name: name)
            context.insert(category)
            try? context.save()
            withAnimation(.snappy(duration: 0.25)) {
                selectedCategoryID = category.id
                selectedFolderID = nil
            }
        }
    }

    private func deleteCategory(_ category: CustomCategory) {
        categoryPendingDelete = nil
        for item in items where item.categoryID == category.id {
            item.categoryID = nil
        }
        if selectedCategoryID == category.id {
            withAnimation(.snappy(duration: 0.25)) {
                selectedCategoryID = nil
                filter = .all
                selectedFolderID = nil
            }
        }
        if LaunchTarget.customID(from: LaunchTarget.currentRaw) == category.id {
            LaunchTarget.setBuiltin(.all)
        }
        context.delete(category)
        try? context.save()
    }

    // MARK: - 小文件夹操作

    private func beginCreateFolder() {
        guard filter.folderScope != nil else { return }
        folderBeingRenamed = nil
        folderNameDraft = ""
        showFolderNameAlert = true
    }

    private func beginRename(_ folder: ClipFolder) {
        folderBeingRenamed = folder
        folderNameDraft = folder.name
        showFolderNameAlert = true
    }

    private func commitFolderName() {
        let name = folderNameDraft.trimmed
        let renaming = folderBeingRenamed
        folderBeingRenamed = nil

        guard !name.isEmpty else {
            notify("文件夹名称不能为空。", delay: 0.5)
            return
        }

        if let folder = renaming {
            let duplicate = folders.contains {
                $0.kindRaw == folder.kindRaw && $0.id != folder.id && $0.name.caseInsensitiveCompare(name) == .orderedSame
            }
            guard !duplicate else {
                notify("已存在同名文件夹「\(name)」。", delay: 0.5)
                return
            }
            folder.name = name
            try? context.save()
        } else {
            guard let scope = filter.folderScope else { return }
            let duplicate = folders.contains {
                $0.kindRaw == scope.rawValue && $0.name.caseInsensitiveCompare(name) == .orderedSame
            }
            guard !duplicate else {
                notify("「\(scope.title)」分类下已有同名文件夹「\(name)」。", delay: 0.5)
                return
            }
            let folder = ClipFolder(name: name, kindRaw: scope.rawValue)
            context.insert(folder)
            try? context.save()
            withAnimation(.snappy(duration: 0.25)) {
                selectedFolderID = folder.id
            }
        }
    }

    private func deleteFolder(_ folder: ClipFolder) {
        folderPendingDelete = nil
        for item in items where item.folderID == folder.id {
            item.folderID = nil
        }
        if selectedFolderID == folder.id {
            withAnimation(.snappy(duration: 0.22)) {
                selectedFolderID = nil
            }
        }
        context.delete(folder)
        try? context.save()
    }

    // MARK: - 单条操作

    private func togglePin(_ item: ClipItem) {
        withAnimation(.snappy(duration: 0.22)) {
            item.isPinned.toggle()
        }
        try? context.save()
    }

    private func deleteItem(_ item: ClipItem) {
        deleteTarget = nil
        if item.clipKind.storesFile {
            MediaStore.remove(relativePath: item.content)
        }
        context.delete(item)
        try? context.save()
    }

    // MARK: - 整理模式操作

    private func toggleEditing() {
        withAnimation(.snappy(duration: 0.25)) {
            isEditing.toggle()
            editSelection = []
        }
    }

    private func beginEditing(selecting item: ClipItem) {
        withAnimation(.snappy(duration: 0.25)) {
            isEditing = true
            editSelection = [item.id]
        }
    }

    private var selectedItems: [ClipItem] {
        items.filter { editSelection.contains($0.id) }
    }

    private func moveItems(from source: IndexSet, to destination: Int) {
        var ordered = visibleItems
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, item) in ordered.enumerated() {
            item.sortIndex = index
        }
        do {
            try context.save()
        } catch {
            notify("保存排序失败：\(error.localizedDescription)")
        }
    }

    private func batchSetPinned(_ pinned: Bool) {
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        for item in targets {
            item.isPinned = pinned
        }
        try? context.save()
        notify(pinned ? "已将 \(targets.count) 项置顶。" : "已取消 \(targets.count) 项的置顶。")
    }

    private func batchMove() {
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        let scopes = Set(targets.map { $0.clipKind.folderScope })
        guard scopes.count == 1 else {
            notify("所选收藏分属不同分类，请只选择同一分类的收藏一起移动。")
            return
        }
        batchMoveItems = targets
        showBatchMoveSheet = true
    }

    private func batchDelete() {
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        for item in targets {
            if item.clipKind.storesFile {
                MediaStore.remove(relativePath: item.content)
            }
            context.delete(item)
        }
        editSelection = []
        try? context.save()
        notify("已删除 \(targets.count) 项收藏。")
    }

    // MARK: - 文件选择与导入

    private func presentMediaFilePicker() {
        pickerPresenter.present(
            contentTypes: [.image, .movie],
            allowsMultipleSelection: true,
            onPick: { urls in
                importMediaFiles(urls)
            },
            onCancel: {}
        )
    }

    /// 自定义分类里导入任意类型的文件（PDF、文档、压缩包、音频等）。
    private func presentAnyFilePicker() {
        guard let categoryID = selectedCategoryID else { return }
        pickerPresenter.present(
            contentTypes: [.data],
            allowsMultipleSelection: true,
            onPick: { urls in
                importAnyFiles(urls, categoryID: categoryID)
            },
            onCancel: {}
        )
    }

    private func importAnyFiles(_ urls: [URL], categoryID: UUID) {
        guard !isImportingMedia, !urls.isEmpty else { return }
        isImportingMedia = true
        mediaProgressText = "正在导入文件…"

        Task {
            var added = 0
            var failed = 0
            for (index, url) in urls.enumerated() {
                mediaProgressText = "正在导入文件 \(index + 1)/\(urls.count)…"
                do {
                    let stored = try await Task.detached(priority: .userInitiated) {
                        try await MediaStore.importGenericFile(at: url)
                    }.value
                    let originalName = url.lastPathComponent.trimmed
                    let item = ClipItem(
                        kind: ClipKind.file.rawValue,
                        title: originalName.isEmpty ? "文件" : originalName,
                        content: stored.relativePath,
                        previewImageData: stored.thumbnailData,
                        categoryID: categoryID
                    )
                    context.insert(item)
                    added += 1
                } catch {
                    failed += 1
                }
            }
            try? context.save()
            isImportingMedia = false
            mediaProgressText = nil
            if failed > 0 {
                notify("已导入 \(added) 个文件，\(failed) 个失败。")
            } else if added > 0 {
                notify("已导入 \(added) 个文件到「\(categoryName(for: categoryID))」。")
            }
        }
    }

    // MARK: - 相册导入

    private func importPhotos(_ selection: [PhotosPickerItem]) {
        guard !isImportingMedia else { return }
        isImportingMedia = true
        mediaProgressText = "正在导入媒体…"
        let targetFolder = defaultFolderForNewItem
        let targetCategory = selectedCategoryID
        let quality = VideoQuality.current

        Task {
            var added = 0
            var failed = 0
            for (index, pickerItem) in selection.enumerated() {
                mediaProgressText = "正在导入 \(index + 1)/\(selection.count)…"
                do {
                    let isMovie = pickerItem.supportedContentTypes.contains { type in
                        type.conforms(to: .movie) || type.conforms(to: .video)
                    }
                    if isMovie {
                        guard let movie = try await pickerItem.loadTransferable(type: MovieTransferable.self) else {
                            failed += 1
                            continue
                        }
                        mediaProgressText = "正在压缩并保存视频 \(index + 1)/\(selection.count)…"
                        let stored = try await Task.detached(priority: .userInitiated) {
                            try await MediaStore.importVideo(at: movie.url, quality: quality)
                        }.value
                        try? FileManager.default.removeItem(at: movie.url)
                        let item = ClipItem(
                            kind: ClipKind.video.rawValue,
                            title: mediaTitle(prefix: "视频"),
                            content: stored.relativePath,
                            previewImageData: stored.thumbnailData,
                            folderID: targetFolder,
                            categoryID: targetCategory
                        )
                        context.insert(item)
                        added += 1
                    } else {
                        guard let data = try await pickerItem.loadTransferable(type: Data.self) else {
                            failed += 1
                            continue
                        }
                        let stored = try await Task.detached(priority: .userInitiated) {
                            try MediaStore.storeImageData(data)
                        }.value
                        let item = ClipItem(
                            kind: ClipKind.image.rawValue,
                            title: mediaTitle(prefix: "图片"),
                            content: stored.relativePath,
                            previewImageData: stored.thumbnailData,
                            folderID: targetFolder,
                            categoryID: targetCategory
                        )
                        context.insert(item)
                        added += 1
                    }
                } catch {
                    failed += 1
                }
            }
            try? context.save()
            isImportingMedia = false
            mediaProgressText = nil
            photoSelection = []
            if failed > 0 {
                notify("已添加 \(added) 项，\(failed) 项导入失败。")
            } else if added > 0 {
                notify("已添加 \(added) 项到收藏。")
            }
        }
    }

    // MARK: - 文件导入媒体

    private func importMediaFiles(_ urls: [URL]) {
        guard !isImportingMedia, !urls.isEmpty else { return }
        isImportingMedia = true
        mediaProgressText = "正在导入媒体…"
        let targetFolder = defaultFolderForNewItem
        let targetCategory = selectedCategoryID
        let quality = VideoQuality.current

        Task {
            var added = 0
            var failed = 0
            for (index, url) in urls.enumerated() {
                mediaProgressText = "正在导入 \(index + 1)/\(urls.count)…"
                let scoped = url.startAccessingSecurityScopedResource()
                let ext = url.pathExtension.isEmpty ? "dat" : url.pathExtension
                let temp = FileManager.default.temporaryDirectory
                    .appendingPathComponent("tingyun-file-\(UUID().uuidString).\(ext)")
                let copied: Bool
                do {
                    try? FileManager.default.removeItem(at: temp)
                    try FileManager.default.copyItem(at: url, to: temp)
                    copied = true
                } catch {
                    copied = false
                }
                if scoped { url.stopAccessingSecurityScopedResource() }
                guard copied else {
                    failed += 1
                    continue
                }

                do {
                    let contentType = (try? temp.resourceValues(forKeys: [.contentTypeKey]))?.contentType
                    let isVideo = contentType?.conforms(to: .movie) == true || contentType?.conforms(to: .video) == true
                    if isVideo {
                        mediaProgressText = "正在压缩并保存视频 \(index + 1)/\(urls.count)…"
                    }
                    let stored: StoredMedia
                    if isVideo {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try await MediaStore.importVideo(at: temp, quality: quality)
                        }.value
                    } else {
                        stored = try await Task.detached(priority: .userInitiated) {
                            try MediaStore.storeImageFile(at: temp)
                        }.value
                    }
                    let item = ClipItem(
                        kind: isVideo ? ClipKind.video.rawValue : ClipKind.image.rawValue,
                        title: mediaTitle(prefix: isVideo ? "视频" : "图片"),
                        content: stored.relativePath,
                        previewImageData: stored.thumbnailData,
                        folderID: targetFolder,
                        categoryID: targetCategory
                    )
                    context.insert(item)
                    added += 1
                } catch {
                    failed += 1
                }
                try? FileManager.default.removeItem(at: temp)
            }
            try? context.save()
            isImportingMedia = false
            mediaProgressText = nil
            if failed > 0 {
                notify("已添加 \(added) 项，\(failed) 项导入失败。")
            } else if added > 0 {
                notify("已添加 \(added) 项到收藏。")
            }
        }
    }

    private func mediaTitle(prefix: String) -> String {
        "\(prefix) · \(Self.titleDateFormatter.string(from: Date()))"
    }

    // MARK: - 提示

    private func notify(_ message: String, delay: Double = 0) {
        if delay > 0 {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                noticeMessage = message
                showNotice = true
            }
        } else {
            noticeMessage = message
            showNotice = true
        }
    }
}
