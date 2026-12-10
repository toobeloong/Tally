import Foundation
import Testing
import SwiftData
@testable import Tally

@Suite("拖拽载荷")
struct DragPayloadTests {
    @Test("项目载荷往返")
    func projectRoundTrip() {
        let id = UUID()
        #expect(DragPayload(rawValue: DragPayload.project(id).rawValue) == .project(id))
    }

    @Test("任务载荷往返")
    func todoRoundTrip() {
        let id = UUID()
        #expect(DragPayload(rawValue: DragPayload.todo(id).rawValue) == .todo(id))
    }

    @Test("裸 UUID 兼容为项目")
    func legacyBareUUIDIsProject() {
        let id = UUID()
        #expect(DragPayload(rawValue: id.uuidString) == .project(id))
    }

    @Test("非法字符串返回 nil")
    func invalidStringReturnsNil() {
        #expect(DragPayload(rawValue: "project:not-a-uuid") == nil)
        #expect(DragPayload(rawValue: "todo:") == nil)
        #expect(DragPayload(rawValue: "hello") == nil)
    }
}

@Suite("自动隐藏已完成")
struct HiddenCompletedTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10)) ?? .now
    }

    private func completedTodo(daysAgo: Int) -> Todo {
        let todo = Todo(title: "已完成任务")
        todo.status = .completed
        todo.completedDate = calendar.date(byAdding: .day, value: -daysAgo, to: now)
        return todo
    }

    @Test("未完成任务永不隐藏")
    func openTodoNeverHidden() {
        let todo = Todo(title: "未完成")
        #expect(!todo.isHiddenCompleted(days: 7, now: now, calendar: calendar))
    }

    @Test("完成未超过阈值天数时保持可见")
    func recentCompletionStaysVisible() {
        #expect(!completedTodo(daysAgo: 3).isHiddenCompleted(days: 7, now: now, calendar: calendar))
    }

    @Test("完成超过阈值天数后隐藏")
    func oldCompletionGetsHidden() {
        #expect(completedTodo(daysAgo: 8).isHiddenCompleted(days: 7, now: now, calendar: calendar))
    }

    @Test("恰好等于阈值边界时保持可见")
    func exactBoundaryStaysVisible() {
        #expect(!completedTodo(daysAgo: 7).isHiddenCompleted(days: 7, now: now, calendar: calendar))
    }

    @Test("缺少完成日期的已完成任务保持可见")
    func missingCompletedDateStaysVisible() {
        let todo = Todo(title: "无完成日期")
        todo.status = .completed
        #expect(!todo.isHiddenCompleted(days: 7, now: now, calendar: calendar))
    }
}

@Suite("任务移动", .serialized)
@MainActor
struct TodoOrganizerTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
    }

    @Test("移动到项目时区域随项目继承")
    func moveToProjectInheritsArea() throws {
        let area = Area(title: "工作")
        let project = Project(title: "产品发布", area: area)
        context.insert(area)
        context.insert(project)
        let todo = Todo(title: "写公告")
        context.insert(todo)
        try context.save()

        TodoOrganizer.move(todo, to: project, in: context)

        #expect(todo.project?.id == project.id)
        #expect(todo.area?.id == area.id)
    }

    @Test("移动到区域时清空项目")
    func moveToAreaClearsProject() throws {
        let area = Area(title: "工作")
        let project = Project(title: "产品发布", area: area)
        context.insert(area)
        context.insert(project)
        let todo = Todo(title: "写公告", project: project, area: area)
        context.insert(todo)
        try context.save()

        TodoOrganizer.move(todo, to: area, in: context)

        #expect(todo.project == nil)
        #expect(todo.area?.id == area.id)
    }

    @Test("移动到空区域后任务不再归属任何区域")
    func moveToNilAreaDetachesTodo() throws {
        let area = Area(title: "工作")
        context.insert(area)
        let todo = Todo(title: "写公告", area: area)
        context.insert(todo)
        try context.save()

        TodoOrganizer.move(todo, to: nil as Area?, in: context)

        #expect(todo.project == nil)
        #expect(todo.area == nil)
    }

    @Test("重复移动到同一项目不会出错")
    func repeatedMoveIsNoOp() throws {
        let project = Project(title: "产品发布")
        context.insert(project)
        let todo = Todo(title: "写公告", project: project)
        context.insert(todo)
        try context.save()

        TodoOrganizer.move(todo, to: project, in: context)

        #expect(todo.project?.id == project.id)
    }
}
