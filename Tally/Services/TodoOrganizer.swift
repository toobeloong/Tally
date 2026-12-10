import Foundation
import SwiftData

/// 任务在项目 / 区域之间移动的共享逻辑，供拖放与上下文菜单复用。
@MainActor
enum TodoOrganizer {
    /// 把任务移动到指定项目，区域跟随项目继承。
    static func move(_ todo: Todo, to project: Project, in context: ModelContext) {
        let alreadyThere = todo.project?.id == project.id && todo.area?.id == project.area?.id
        guard !alreadyThere else { return }
        todo.project = project
        todo.area = project.area
        todo.modifiedDate = .now
        try? context.save()
    }

    /// 把任务移出项目并归入区域（区域为 nil 表示不收进任何区域）。
    static func move(_ todo: Todo, to area: Area?, in context: ModelContext) {
        let alreadyThere = todo.project == nil && todo.area?.id == area?.id
        guard !alreadyThere else { return }
        todo.project = nil
        todo.area = area
        todo.modifiedDate = .now
        try? context.save()
    }
}
