import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 原生 UIKit 文档选择器。
///
/// SwiftUI 的 `.fileImporter` 在部分真机 / 系统版本上存在已知问题：文件没有变灰但点击毫无反应、
/// 选择器不关闭、回调也不触发。这里改为直接使用 `UIDocumentPickerViewController`，
/// 并从当前最上层的视图控制器弹出，行为与系统「文件」App 一致。
@MainActor
final class DocumentPickerPresenter: NSObject, ObservableObject {
    private var onPick: (@MainActor ([URL]) -> Void)?
    private var onCancel: (@MainActor () -> Void)?

    /// 弹出文件选择器。
    /// - Parameters:
    ///   - contentTypes: 允许选择的文件类型；包含 `.data` 时任意普通文件都可选，由导入服务再校验格式。
    ///   - allowsMultipleSelection: 是否允许多选。
    ///   - onPick: 用户选中文件后回调（在主线程）。
    ///   - onCancel: 用户取消或无法弹出时回调（在主线程）。
    func present(
        contentTypes: [UTType],
        allowsMultipleSelection: Bool = false,
        onPick: @escaping @MainActor ([URL]) -> Void,
        onCancel: @escaping @MainActor () -> Void
    ) {
        self.onPick = onPick
        self.onCancel = onCancel

        // asCopy: true —— 系统会把选中的文件复制到 App 临时目录再交付，
        // 省去安全作用域权限问题，读取最稳。
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = allowsMultipleSelection
        picker.shouldShowFileExtensions = true
        picker.modalPresentationStyle = .formSheet

        guard let host = Self.topViewController() else {
            self.onPick = nil
            self.onCancel = nil
            onCancel()
            return
        }
        host.present(picker, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

extension DocumentPickerPresenter: UIDocumentPickerDelegate {
    nonisolated func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        Task { @MainActor in
            let handler = self.onPick
            self.onPick = nil
            self.onCancel = nil
            handler?(urls)
        }
    }

    nonisolated func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        Task { @MainActor in
            let handler = self.onCancel
            self.onPick = nil
            self.onCancel = nil
            handler?()
        }
    }
}
