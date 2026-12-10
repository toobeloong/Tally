import SwiftUI
import SwiftData

struct TodoMoveMenu: View {
    var todo: Todo

    @Environment(\.modelContext) private var context
    @Query(sort: \Project.sortOrder) private var projects: [Project]

    var body: some View {
        Menu("移动到项目") {
            ForEach(orderedProjects) { project in
                Button(pathLabel(for: project)) {
                    TodoOrganizer.move(todo, to: project, in: context)
                }
                .disabled(todo.project?.id == project.id)
            }
            if todo.project != nil {
                Divider()
                Button("移出项目") {
                    TodoOrganizer.move(todo, to: todo.project?.area, in: context)
                }
            }
        }
    }

    private var orderedProjects: [Project] {
        projects
            .filter { !$0.isArchived }
            .sorted { lhs, rhs in
                let lhsArea = lhs.area?.sortOrder ?? -1
                let rhsArea = rhs.area?.sortOrder ?? -1
                if lhsArea != rhsArea { return lhsArea < rhsArea }
                return lhs.sortOrder < rhs.sortOrder
            }
    }

    private func pathLabel(for project: Project) -> String {
        var components = [project.title]
        var parent = project.parent
        while let node = parent {
            components.insert(node.title, at: 0)
            parent = node.parent
        }
        if let area = project.area {
            components.insert(area.title, at: 0)
        }
        return components.joined(separator: " / ")
    }
}
