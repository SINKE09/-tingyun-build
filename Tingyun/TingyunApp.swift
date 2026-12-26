import SwiftUI
import SwiftData

@main
struct TingyunApp: App {
    private let container: ModelContainer

    init() {
        do {
            // 新增 ClipFolder 实体与 ClipItem.folderID 可选字段，属于轻量迁移，已有数据会自动保留。
            container = try ModelContainer(for: ClipItem.self, ClipFolder.self, CustomCategory.self)
        } catch {
            fatalError("无法初始化停云的数据存储：\(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.25, green: 0.80, blue: 0.96))
        }
        .modelContainer(container)
    }
}
