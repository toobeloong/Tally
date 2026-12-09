import Foundation
import SwiftData

@Model
final class ChecklistItem {
    var id: UUID = UUID()
    var title: String = ""
    var isDone: Bool = false
    var sortOrder: Double = 0
    var createdDate: Date = Date.now

    var todo: Todo?

    init(title: String, isDone: Bool = false, sortOrder: Double = 0, todo: Todo? = nil) {
        self.title = title
        self.isDone = isDone
        self.sortOrder = sortOrder
        self.todo = todo
        self.createdDate = .now
    }
}
