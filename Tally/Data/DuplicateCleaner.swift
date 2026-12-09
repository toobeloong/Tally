import Foundation
import SwiftData

@MainActor
enum DuplicateCleaner {
    struct Summary: Equatable {
        var todoGroups = 0
        var removableTodos = 0
        var projectGroups = 0
        var removableProjects = 0
        var areaGroups = 0
        var removableAreas = 0

        var totalRemovable: Int { removableTodos + removableProjects + removableAreas }

        var message: String {
            if totalRemovable == 0 {
                return "没有发现重复数据。"
            }
            var parts: [String] = []
            if removableTodos > 0 {
                parts.append("任务 \(removableTodos) 条（\(todoGroups) 组）")
            }
            if removableProjects > 0 {
                parts.append("项目 \(removableProjects) 个（\(projectGroups) 组）")
            }
            if removableAreas > 0 {
                parts.append("区域 \(removableAreas) 个（\(areaGroups) 组）")
            }
            return "发现重复：" + parts.joined(separator: "、") + "。清理后每组保留最早创建的一条，相关任务与子项目会自动归到保留项下。"
        }
    }

    static func preview(context: ModelContext) throws -> Summary {
        let areas = try context.fetch(FetchDescriptor<Area>())
        let projects = try context.fetch(FetchDescriptor<Project>())
        let todos = try context.fetch(FetchDescriptor<Todo>())

        var summary = Summary()
        let areaStats = duplicateStats(keys: areas.map(\.title))
        summary.areaGroups = areaStats.groups
        summary.removableAreas = areaStats.removable

        let projectStats = duplicateStats(keys: projects.map { projectKey($0) })
        summary.projectGroups = projectStats.groups
        summary.removableProjects = projectStats.removable

        let todoStats = duplicateStats(keys: todos.compactMap { TodoFingerprint.make(for: $0) })
        summary.todoGroups = todoStats.groups
        summary.removableTodos = todoStats.removable
        return summary
    }

    static func removeDuplicates(context: ModelContext) throws -> Summary {
        let summary = try preview(context: context)
        guard summary.totalRemovable > 0 else { return summary }

        var areaKeepers: [String: Area] = [:]
        for area in sortedByAge(try context.fetch(FetchDescriptor<Area>())) {
            if let keeper = areaKeepers[area.title] {
                retarget(area: area, to: keeper, context: context)
                context.delete(area)
            } else {
                areaKeepers[area.title] = area
            }
        }

        var projectKeepers: [String: Project] = [:]
        for project in sortedByAge(try context.fetch(FetchDescriptor<Project>())) {
            let key = projectKey(project)
            if let keeper = projectKeepers[key] {
                retarget(project: project, to: keeper, context: context)
                context.delete(project)
            } else {
                projectKeepers[key] = project
            }
        }

        var todoKeepers: [String: Todo] = [:]
        for todo in sortedByAge(try context.fetch(FetchDescriptor<Todo>())) {
            guard let fingerprint = TodoFingerprint.make(for: todo) else { continue }
            if todoKeepers[fingerprint] != nil {
                context.delete(todo)
            } else {
                todoKeepers[fingerprint] = todo
            }
        }

        try context.save()
        return summary
    }

    private static func projectKey(_ project: Project) -> String {
        [project.title, project.area?.title ?? ""].joined(separator: "\u{1F}")
    }

    private static func duplicateStats(keys: [String]) -> (groups: Int, removable: Int) {
        var counts: [String: Int] = [:]
        for key in keys {
            counts[key, default: 0] += 1
        }
        let duplicates = counts.values.filter { $0 > 1 }
        return (duplicates.count, duplicates.reduce(0) { $0 + $1 - 1 })
    }

    private static func retarget(area source: Area, to keeper: Area, context: ModelContext) {
        let projects = (try? context.fetch(FetchDescriptor<Project>())) ?? []
        for project in projects where project.area?.id == source.id {
            project.area = keeper
        }
        let todos = (try? context.fetch(FetchDescriptor<Todo>())) ?? []
        for todo in todos where todo.area?.id == source.id {
            todo.area = keeper
        }
    }

    private static func retarget(project source: Project, to keeper: Project, context: ModelContext) {
        let todos = (try? context.fetch(FetchDescriptor<Todo>())) ?? []
        for todo in todos where todo.project?.id == source.id {
            todo.project = keeper
        }
        let projects = (try? context.fetch(FetchDescriptor<Project>())) ?? []
        for project in projects where project.parent?.id == source.id {
            project.parent = keeper
        }
    }

    private static func sortedByAge(_ areas: [Area]) -> [Area] {
        areas.sorted { ($0.createdDate, $0.id.uuidString) < ($1.createdDate, $1.id.uuidString) }
    }

    private static func sortedByAge(_ projects: [Project]) -> [Project] {
        projects.sorted { ($0.createdDate, $0.id.uuidString) < ($1.createdDate, $1.id.uuidString) }
    }

    private static func sortedByAge(_ todos: [Todo]) -> [Todo] {
        todos.sorted { ($0.createdDate, $0.id.uuidString) < ($1.createdDate, $1.id.uuidString) }
    }
}
