import Foundation
import SwiftData

/// 任务完成与重复任务推进的唯一入口，避免各视图各写一套。
@MainActor
enum CompletionEngine {
    static func complete(_ todo: Todo, in context: ModelContext, now: Date = .now) {
        guard todo.isOpen else { return }

        let rule = todo.repeatRule
        let originalWhen = todo.whenDate
        let originalDeadline = todo.deadline

        todo.status = .completed
        todo.completedDate = now
        todo.modifiedDate = now

        guard let rule else {
            return
        }

        let nextDate = rule.nextDate(from: originalWhen, completionDate: now)
        let seriesID = todo.repeatSeriesID ?? todo.id
        todo.repeatSeriesID = seriesID

        let nextDeadline: Date?
        if let originalDeadline, let originalWhen {
            let offset = originalDeadline.timeIntervalSince(originalWhen)
            nextDeadline = nextDate.addingTimeInterval(offset)
        } else {
            nextDeadline = originalDeadline
        }

        let nextTodo = Todo(
            title: todo.title,
            notes: todo.notes,
            whenDate: nextDate,
            deadline: nextDeadline,
            project: todo.project,
            area: todo.area,
            isSomeday: false,
            sortOrder: todo.sortOrder
        )
        nextTodo.repeatRule = rule
        nextTodo.repeatSeriesID = seriesID
        nextTodo.tags = todo.tags
        nextTodo.reminderDate = nil

        context.insert(nextTodo)

        // 复制清单项，全部重置为未完成；已取消的不带入下一期。
        for item in todo.activeChecklist {
            let copy = ChecklistItem(
                title: item.title,
                isDone: false,
                sortOrder: item.sortOrder,
                todo: nextTodo
            )
            context.insert(copy)
            nextTodo.checklist.append(copy)
        }
    }

    static func uncomplete(_ todo: Todo) {
        todo.status = .open
        todo.completedDate = nil
        todo.modifiedDate = .now
    }
}
