import Foundation
import SwiftData

@Model
final class Area {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var sortOrder: Double = 0
    var createdDate: Date = Date.now

    @Relationship(deleteRule: .nullify, inverse: \Project.area)
    var projects: [Project] = []

    @Relationship(deleteRule: .nullify, inverse: \Todo.area)
    var todos: [Todo] = []

    init(title: String, notes: String = "", sortOrder: Double = 0) {
        self.title = title
        self.notes = notes
        self.sortOrder = sortOrder
        self.createdDate = .now
    }

    var openTodos: [Todo] {
        todos.filter { $0.status == .open }
    }

    var allOpenTodos: [Todo] {
        let direct = openTodos
        let fromProjects = projects.flatMap(\.openTodos)
        return direct + fromProjects
    }

    var progress: Double {
        let direct = todos
        let fromProjects = projects.flatMap(\.todos)
        let all = direct + fromProjects
        guard !all.isEmpty else { return 0 }
        let done = all.filter { $0.status == .completed }.count
        return Double(done) / Double(all.count)
    }
}
