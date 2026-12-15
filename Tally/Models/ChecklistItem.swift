import Foundation
import SwiftData

@Model
final class ChecklistItem {
    var id: UUID = UUID()
    var title: String = ""
    var isDone: Bool = false
    var sortOrder: Double = 0
    var createdDate: Date = Date.now

    /// 取消时间；非空表示已取消——保留记录但不参与进度计数。
    var cancelledDate: Date?

    var todo: Todo?

    init(title: String, isDone: Bool = false, sortOrder: Double = 0, todo: Todo? = nil) {
        self.title = title
        self.isDone = isDone
        self.sortOrder = sortOrder
        self.todo = todo
        self.createdDate = .now
    }

    var isCancelled: Bool { cancelledDate != nil }
}
