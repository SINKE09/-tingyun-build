import SwiftUI

/// 主页「长按直接拖动排序」的共享状态：
/// 拖拽开始时记录当前可见条目的顺序与置顶情况，拖动经过其他卡片时即时重排。
final class ClipDragState: ObservableObject {
    @Published var draggingID: UUID?
    var order: [UUID] = []
    var pinned: [UUID: Bool] = [:]
    private var resetWork: DispatchWorkItem?
    private var lastEnteredAt = Date.distantPast

    func begin(dragging id: UUID, visibleItems: [ClipItem]) {
        cancelReset()
        lastEnteredAt = Date()
        order = visibleItems.map(\.id)
        pinned = Dictionary(uniqueKeysWithValues: visibleItems.map { ($0.id, $0.isPinned) })
        draggingID = id
    }

    func end() {
        cancelReset()
        draggingID = nil
    }

    func cancelReset() {
        resetWork?.cancel()
        resetWork = nil
    }

    /// 进入某个卡片 / 行时调用：记录时间并取消之前的复位计划。
    func markEntered() {
        cancelReset()
        lastEnteredAt = Date()
    }

    /// 离开某个卡片 / 行时调用。
    /// 在两个卡片之间滑动时「进入新卡片」与「离开旧卡片」几乎同时发生且先后顺序不固定：
    /// 如果刚进入过新卡片（0.25 秒内），这次离开只是一次经过，不复位；
    /// 只有真正拖到空白处松手时才延时复位拖动高亮。
    func scheduleResetIfLeaving(after seconds: Double = 0.8) {
        guard Date().timeIntervalSince(lastEnteredAt) >= 0.25 else { return }
        scheduleReset(after: seconds)
    }

    private func scheduleReset(after seconds: Double) {
        cancelReset()
        let current = draggingID
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.draggingID == current {
                self.end()
            }
        }
        resetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// 把正在拖动的条目移动到 targetID 的位置；置顶项与普通项之间不交叉（置顶始终最前）。
    /// 返回是否发生了移动。
    func move(dragging draggingID: UUID, over targetID: UUID) -> Bool {
        guard draggingID != targetID else { return false }
        if let a = pinned[draggingID], let b = pinned[targetID], a != b { return false }
        guard let from = order.firstIndex(of: draggingID),
              let to = order.firstIndex(of: targetID), from != to else { return false }
        order.remove(at: from)
        order.insert(draggingID, at: to)
        return true
    }
}

/// 卡片 / 列表行上的拖放代理：手指拖动经过其他项时调用重排，松手结束拖拽。
struct ClipDropDelegate: DropDelegate {
    let targetID: UUID
    let state: ClipDragState
    let onReorder: () -> Void
    let onFinish: () -> Void

    func dropEntered(info: DropInfo) {
        state.markEntered()
        guard let draggingID = state.draggingID else { return }
        withAnimation(.snappy(duration: 0.2)) {
            if state.move(dragging: draggingID, over: targetID) {
                onReorder()
            }
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        onFinish()
        return true
    }

    func dropExited(info: DropInfo) {
        state.scheduleResetIfLeaving()
    }
}
