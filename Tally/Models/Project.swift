import Foundation
import SwiftData

@Model
final class Project {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var colorHex: String = "#2D7AF9"
    var sortOrder: Double = 0
    var createdDate: Date = Date.now
    var completedDate: Date?
    var isArchived: Bool = false

    var area: Area?

    var parent: Project?

    @Relationship(deleteRule: .cascade, inverse: \Project.parent)
    var children: [Project] = []

    @Relationship(deleteRule: .nullify, inverse: \Todo.project)
    var todos: [Todo] = []

    @Relationship(inverse: \Tag.projects)
    var tags: [Tag] = []

    init(
        title: String,
        notes: String = "",
        colorHex: String = "#2D7AF9",
        area: Area? = nil,
        sortOrder: Double = 0
    ) {
        self.title = title
        self.notes = notes
        self.colorHex = colorHex
        self.area = area
        self.sortOrder = sortOrder
        self.createdDate = .now
    }

    var openTodos: [Todo] {
        todos.filter { $0.status == .open }
    }

    var allTodosIncludingChildren: [Todo] {
        todos + children.flatMap(\.allTodosIncludingChildren)
    }

    var completedTodos: [Todo] {
        todos.filter { $0.status == .completed }
    }

    var isCompleted: Bool {
        let all = allTodosIncludingChildren
        return !all.isEmpty && all.allSatisfy { $0.status != .open }
    }

    var progress: Double {
        let all = allTodosIncludingChildren
        guard !all.isEmpty else { return 0 }
        let done = all.filter { $0.status == .completed }.count
        return Double(done) / Double(all.count)
    }
}
