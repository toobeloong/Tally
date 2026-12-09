import Foundation
import SwiftData

@Model
final class Tag {
    var id: UUID = UUID()
    var title: String = ""
    var colorHex: String = "#8E8E93"
    var sortOrder: Double = 0
    var createdDate: Date = Date.now

    /// 反向关系由 Todo.tags / Project.tags 声明，此处不再重复声明 inverse，
    /// 否则会触发 SwiftData 宏展开的循环引用。
    var todos: [Todo] = []

    var projects: [Project] = []

    init(title: String, colorHex: String = "#8E8E93", sortOrder: Double = 0) {
        self.title = title
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdDate = .now
    }

    var openTodos: [Todo] {
        todos.filter { $0.status == .open }
    }
}
