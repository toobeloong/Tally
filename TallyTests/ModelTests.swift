import Foundation
import Testing
import SwiftData
@testable import Tally

@Suite("任务分桶")
struct TodoBucketTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10)) ?? .now
    }

    @Test("没有项目、区域和日期的任务进入收件箱")
    func inboxForUnfiledTask() {
        let todo = Todo(title: "买咖啡豆")
        #expect(todo.bucket(now: now, calendar: calendar) == .inbox)
    }

    @Test("计划日为今天的任务进入今天")
    func todayForTodayDate() {
        let todo = Todo(title: "写周报", whenDate: calendar.startOfDay(for: now))
        #expect(todo.bucket(now: now, calendar: calendar) == .today)
    }

    @Test("计划日为过去的任务仍然进入今天")
    func todayForOverdueDate() {
        let past = calendar.date(byAdding: .day, value: -3, to: now) ?? now
        let todo = Todo(title: "补交材料", whenDate: past)
        #expect(todo.bucket(now: now, calendar: calendar) == .today)
    }

    @Test("计划日在未来的任务进入即将")
    func upcomingForFutureDate() {
        let future = calendar.date(byAdding: .day, value: 2, to: now) ?? now
        let todo = Todo(title: "预订机票", whenDate: future)
        #expect(todo.bucket(now: now, calendar: calendar) == .upcoming)
    }

    @Test("标记某天的任务进入某天")
    func somedayForFlaggedTask() {
        let todo = Todo(title: "学冲浪", isSomeday: true)
        #expect(todo.bucket(now: now, calendar: calendar) == .someday)
    }

    @Test("有项目但无日期的任务进入随时")
    func anytimeForProjectTask() {
        let project = Project(title: "产品发布")
        let todo = Todo(title: "准备演示稿", project: project)
        #expect(todo.bucket(now: now, calendar: calendar) == .anytime)
    }

    @Test("已完成任务进入日志")
    func logbookForCompletedTask() {
        let todo = Todo(title: "已完成的事")
        todo.status = .completed
        todo.completedDate = now
        #expect(todo.bucket(now: now, calendar: calendar) == .logbook)
    }

    @Test("截止日已过且无计划日的任务进入今天")
    func todayForOverdueDeadline() {
        let past = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let todo = Todo(title: "提交报销", deadline: past, project: Project(title: "行政"))
        #expect(todo.bucket(now: now, calendar: calendar) == .today)
    }
}

@Suite("重复规则")
struct RepeatRuleTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar
    }()

    private var base: Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: 31, hour: 9)) ?? .now
    }

    @Test("按计划日推进：每天")
    func dailyBySchedule() {
        let rule = RepeatRule(unit: .day, interval: 1, anchor: .scheduledDate)
        let next = rule.nextDate(from: base, completionDate: base.addingTimeInterval(86_400 * 5), calendar: calendar)
        #expect(next == calendar.date(byAdding: .day, value: 1, to: base))
    }

    @Test("按完成日推进：每周")
    func weeklyByCompletion() {
        let rule = RepeatRule(unit: .week, interval: 1, anchor: .completionDate)
        let completion = base.addingTimeInterval(86_400 * 3)
        let next = rule.nextDate(from: base, completionDate: completion, calendar: calendar)
        #expect(next == calendar.date(byAdding: .weekOfYear, value: 1, to: completion))
    }

    @Test("按计划日推进：每月月末会自动落到下个月最后一天")
    func monthlyClampsToEndOfMonth() {
        let rule = RepeatRule(unit: .month, interval: 1, anchor: .scheduledDate)
        let next = rule.nextDate(from: base, completionDate: base, calendar: calendar)
        let components = calendar.dateComponents([.year, .month, .day], from: next)
        #expect(components.year == 2026)
        #expect(components.month == 2)
        #expect(components.day == 28)
    }

    @Test("间隔为 0 会被规整为 1")
    func intervalFloorIsOne() {
        let rule = RepeatRule(unit: .day, interval: 0, anchor: .scheduledDate)
        #expect(rule.interval == 1)
    }

    @Test("Codable 往返后语义不变")
    func codableRoundTrip() throws {
        let rule = RepeatRule(unit: .week, interval: 2, anchor: .completionDate)
        let data = try JSONEncoder().encode(rule)
        let decoded = try JSONDecoder().decode(RepeatRule.self, from: data)
        #expect(decoded == rule)
    }
}

@Suite("排序辅助")
struct SortHelperTests {
    @Test("两端都有值时取中值")
    func midpointBetweenBoth() {
        #expect(SortHelper.midpoint(between: 10, and: 20) == 15)
    }

    @Test("只有下界时向下递增")
    func midpointWithLowerOnly() {
        #expect(SortHelper.midpoint(between: 10, and: nil) == 11)
    }

    @Test("只有上界时向上递减")
    func midpointWithUpperOnly() {
        #expect(SortHelper.midpoint(between: nil, and: 10) == 9)
    }
}

@Suite("SwiftData 集成", .serialized)
@MainActor
struct SwiftDataIntegrationTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
    }

    private func makeContext() throws -> ModelContext {
        context
    }

    @Test("多对多标签关系在两侧都可见")
    @MainActor
    func manyToManyTags() throws {
        let context = try makeContext()
        let todo = Todo(title: "整理发布清单")
        let tag = Tag(title: "紧急")
        context.insert(todo)
        context.insert(tag)

        todo.tags = [tag]
        try context.save()

        #expect(todo.tags.count == 1)
        #expect(tag.todos.count == 1)
    }

    @Test("清单项随任务级联删除")
    @MainActor
    func checklistCascadeDelete() throws {
        let context = try makeContext()
        let todo = Todo(title: "有子项的任务")
        context.insert(todo)

        let item = ChecklistItem(title: "子项", todo: todo)
        context.insert(item)
        todo.checklist.append(item)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<ChecklistItem>()).count == 1)

        context.delete(todo)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<ChecklistItem>()).count == 0)
    }

    @Test("完成重复任务时生成下一实例并复制标签与清单")
    @MainActor
    func repeatGeneratesNextInstance() throws {
        let context = try makeContext()
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))

        let tag = Tag(title: "例行")
        context.insert(tag)

        let todo = Todo(title: "每周复盘", whenDate: start)
        context.insert(todo)
        todo.repeatRule = RepeatRule(unit: .week, interval: 1, anchor: .scheduledDate)
        todo.tags = [tag]

        let item = ChecklistItem(title: "回顾本周", todo: todo)
        context.insert(item)
        todo.checklist.append(item)

        try context.save()

        CompletionEngine.complete(todo, in: context)
        try context.save()

        let all = try context.fetch(FetchDescriptor<Todo>(sortBy: [SortDescriptor(\.createdDate)]))
        #expect(all.count == 2)
        #expect(todo.status == .completed)

        let next = try #require(all.first { $0.id != todo.id })
        #expect(next.status == .open)
        #expect(next.whenDate == calendar.date(byAdding: .weekOfYear, value: 1, to: start))
        #expect(next.tags.count == 1)
        #expect(next.checklist.count == 1)
        #expect(next.checklist.first?.isDone == false)
        #expect(next.repeatRule != nil)
    }

    @Test("项目删除不会删除其任务，只解除关联")
    @MainActor
    func projectDeleteNullifiesTodo() throws {
        let context = try makeContext()
        let project = Project(title: "临时项目")
        context.insert(project)

        let todo = Todo(title: "隶属任务", project: project)
        context.insert(todo)
        try context.save()

        context.delete(project)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<Todo>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.project == nil)
    }

    @Test("子项目关系可双向访问")
    @MainActor
    func nestedProjectRelationship() throws {
        let context = try makeContext()
        let parent = Project(title: "产品发布")
        context.insert(parent)
        let child = Project(title: "落地页")
        child.parent = parent
        context.insert(child)
        try context.save()

        #expect(parent.children.count == 1)
        #expect(child.parent?.id == parent.id)
    }

    @Test("删除父项目会级联删除子项目")
    @MainActor
    func deletingParentCascadesChildren() throws {
        let context = try makeContext()
        let parent = Project(title: "产品发布")
        context.insert(parent)
        let child = Project(title: "落地页")
        child.parent = parent
        context.insert(child)
        try context.save()

        context.delete(parent)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<Project>()).isEmpty)
    }

    @Test("父项目进度包含子项目任务")
    @MainActor
    func parentProgressIncludesChildren() throws {
        let context = try makeContext()
        let parent = Project(title: "产品发布")
        context.insert(parent)
        let child = Project(title: "落地页")
        child.parent = parent
        context.insert(child)

        let own = Todo(title: "定稿", project: parent)
        let nested = Todo(title: "切图", project: child)
        context.insert(own)
        context.insert(nested)
        try context.save()

        #expect(parent.allTodosIncludingChildren.count == 2)
        #expect(parent.progress == 0)

        nested.status = .completed
        try context.save()
        #expect(parent.progress == 0.5)
    }
}

@Suite("导出时间过滤")
struct ExportFilterTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .now
    }

    @Test("本月按创建时间过滤")
    func thisMonthByCreatedDate() {
        let now = date(2026, 12, 7)
        let inside = Todo(title: "本月创建")
        inside.createdDate = date(2026, 12, 1)
        let outside = Todo(title: "上月创建")
        outside.createdDate = date(2026, 11, 30)

        let result = ExportService.filterTodos(
            [inside, outside],
            range: .thisMonth,
            field: .created,
            calendar: calendar,
            now: now
        )
        #expect(result.map(\.title) == ["本月创建"])
    }

    @Test("本年按创建时间过滤")
    func thisYearByCreatedDate() {
        let now = date(2026, 12, 7)
        let december = Todo(title: "今年十二月")
        december.createdDate = date(2026, 12, 1)
        let february = Todo(title: "今年二月")
        february.createdDate = date(2026, 2, 1)
        let lastYear = Todo(title: "去年")
        lastYear.createdDate = date(2025, 12, 31)

        let result = ExportService.filterTodos(
            [december, february, lastYear],
            range: .thisYear,
            field: .created,
            calendar: calendar,
            now: now
        )
        #expect(result.count == 2)
        #expect(!result.contains { $0.title == "去年" })
    }

    @Test("自定义范围按完成时间过滤且包含边界日")
    func customRangeByCompletedDate() {
        let start = date(2026, 12, 1)
        let end = date(2026, 12, 3)
        let first = Todo(title: "第一天")
        first.completedDate = date(2026, 12, 1)
        let last = Todo(title: "结束日")
        last.completedDate = date(2026, 12, 3)
        let after = Todo(title: "范围外")
        after.completedDate = date(2026, 12, 4)

        let result = ExportService.filterTodos(
            [first, last, after],
            range: .custom,
            field: .completed,
            customStart: start,
            customEnd: end,
            calendar: calendar,
            now: end
        )
        #expect(result.count == 2)
        #expect(!result.contains { $0.title == "范围外" })
    }

    @Test("按完成时间过滤时未完成任务被排除")
    func completedFilterExcludesOpenTodos() {
        let open = Todo(title: "未完成")
        open.createdDate = date(2026, 12, 1)
        let done = Todo(title: "已完成")
        done.completedDate = date(2026, 12, 2)

        let result = ExportService.filterTodos(
            [open, done],
            range: .thisMonth,
            field: .completed,
            calendar: calendar,
            now: date(2026, 12, 7)
        )
        #expect(result.map(\.title) == ["已完成"])
    }
}

@Suite("导入还原", .serialized)
@MainActor
struct ImportRoundTripTests {
    @Test("导出后导入可还原任务、标签、清单、层级与重复规则")
    func exportImportRoundTrip() throws {
        let source = try ModelContainerFactory.makeInMemoryContainer()
        let sourceContext = source.mainContext

        let area = Area(title: "工作")
        sourceContext.insert(area)
        let project = Project(title: "产品发布", area: area)
        sourceContext.insert(project)
        let child = Project(title: "落地页", area: area)
        child.parent = project
        sourceContext.insert(child)

        let tag = Tally.Tag(title: "紧急")
        sourceContext.insert(tag)

        let todo = Todo(title: "写公告", whenDate: Date(timeIntervalSince1970: 1_800_000_000), project: child)
        sourceContext.insert(todo)
        todo.repeatRule = RepeatRule(unit: .week, interval: 2, anchor: .completionDate)
        todo.repeatSeriesID = UUID()
        todo.tags = [tag]

        let item = ChecklistItem(title: "列卖点", isDone: true, todo: todo)
        sourceContext.insert(item)
        todo.checklist.append(item)
        try sourceContext.save()

        let data = try ExportService.makeData(
            format: .json,
            areas: try sourceContext.fetch(FetchDescriptor<Area>()),
            projects: try sourceContext.fetch(FetchDescriptor<Project>()),
            tags: try sourceContext.fetch(FetchDescriptor<Tally.Tag>()),
            todos: try sourceContext.fetch(FetchDescriptor<Todo>())
        )

        let target = try ModelContainerFactory.makeInMemoryContainer()
        let targetContext = target.mainContext
        let summary = try ImportService.importBackup(data: data, into: targetContext, mode: .replace)

        #expect(summary.areas == 1)
        #expect(summary.projects == 2)
        #expect(summary.tags == 1)
        #expect(summary.todos == 1)

        let restored = try #require(try targetContext.fetch(FetchDescriptor<Todo>()).first)
        #expect(restored.title == "写公告")
        #expect(restored.project?.title == "落地页")
        #expect(restored.project?.parent?.title == "产品发布")
        #expect(restored.area?.title == "工作")
        #expect(restored.repeatRule?.interval == 2)
        #expect(restored.repeatRule?.anchor == .completionDate)
        #expect(restored.tags.first?.title == "紧急")
        #expect(restored.checklist.first?.title == "列卖点")
        #expect(restored.checklist.first?.isDone == true)
    }

    @Test("合并导入按 id 跳过已存在任务")
    func mergeImportSkipsDuplicates() throws {
        let source = try ModelContainerFactory.makeInMemoryContainer()
        let sourceContext = source.mainContext
        let todo = Todo(title: "唯一任务")
        sourceContext.insert(todo)
        try sourceContext.save()

        let data = try ExportService.makeData(
            format: .json,
            areas: [],
            projects: [],
            tags: [],
            todos: [todo]
        )

        let target = try ModelContainerFactory.makeInMemoryContainer()
        let targetContext = target.mainContext
        _ = try ImportService.importBackup(data: data, into: targetContext, mode: .merge)
        let second = try ImportService.importBackup(data: data, into: targetContext, mode: .merge)

        #expect(second.skippedTodos == 1)
        #expect(try targetContext.fetch(FetchDescriptor<Todo>()).count == 1)
    }

    @Test("替换导入会清空现有数据")
    func replaceImportClearsExistingData() throws {
        let source = try ModelContainerFactory.makeInMemoryContainer()
        let sourceContext = source.mainContext
        let todo = Todo(title: "备份任务")
        sourceContext.insert(todo)
        try sourceContext.save()

        let data = try ExportService.makeData(
            format: .json,
            areas: [],
            projects: [],
            tags: [],
            todos: [todo]
        )

        let target = try ModelContainerFactory.makeInMemoryContainer()
        let targetContext = target.mainContext
        let stale = Todo(title: "旧数据")
        targetContext.insert(stale)
        try targetContext.save()

        _ = try ImportService.importBackup(data: data, into: targetContext, mode: .replace)

        let todos = try targetContext.fetch(FetchDescriptor<Todo>())
        #expect(todos.count == 1)
        #expect(todos.first?.title == "备份任务")
    }

    @Test("合并导入跳过同内容不同 id 的任务")
    func mergeImportSkipsSameContentDifferentID() throws {
        let backupContainer = try ModelContainerFactory.makeInMemoryContainer()
        let backupContext = backupContainer.mainContext
        let backupTodo = Todo(title: "写公告", notes: "重点卖点", whenDate: Date(timeIntervalSince1970: 1_800_000_000))
        backupContext.insert(backupTodo)
        try backupContext.save()

        let data = try ExportService.makeData(
            format: .json,
            areas: [],
            projects: [],
            tags: [],
            todos: [backupTodo]
        )

        let target = try ModelContainerFactory.makeInMemoryContainer()
        let targetContext = target.mainContext
        let existing = Todo(
            title: "写公告",
            notes: "重点卖点",
            whenDate: Date(timeIntervalSince1970: 1_800_086_400)
        )
        targetContext.insert(existing)
        try targetContext.save()

        let summary = try ImportService.importBackup(data: data, into: targetContext, mode: .merge)
        #expect(summary.skippedTodos == 1)
        #expect(try targetContext.fetch(FetchDescriptor<Todo>()).count == 1)
    }

    @Test("重复清理按内容保留最早创建的一条")
    func duplicateCleanerKeepsOldest() throws {
        let container = try ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let when = Date(timeIntervalSince1970: 1_800_000_000)

        let older = Todo(title: "晨间阅读", whenDate: when)
        older.createdDate = Date(timeIntervalSince1970: 1_000_000_000)
        let newer = Todo(title: "晨间阅读", whenDate: when)
        newer.createdDate = Date(timeIntervalSince1970: 2_000_000_000)
        let distinct = Todo(title: "晨间阅读", notes: "另一条", whenDate: when)
        distinct.createdDate = Date(timeIntervalSince1970: 1_500_000_000)

        let repeatRule = RepeatRule(unit: .day, interval: 1, anchor: .scheduledDate)
        let seriesID = UUID()
        let repeatingToday = Todo(title: "晨间阅读", whenDate: when)
        repeatingToday.repeatRule = repeatRule
        repeatingToday.repeatSeriesID = seriesID
        let repeatingTomorrow = Todo(title: "晨间阅读", whenDate: when.addingTimeInterval(86_400))
        repeatingTomorrow.repeatRule = repeatRule
        repeatingTomorrow.repeatSeriesID = seriesID

        [older, newer, distinct, repeatingToday, repeatingTomorrow].forEach(context.insert)
        try context.save()

        let preview = try DuplicateCleaner.preview(context: context)
        #expect(preview.todoGroups == 1)
        #expect(preview.removableTodos == 1)

        let summary = try DuplicateCleaner.removeDuplicates(context: context)
        #expect(summary.removableTodos == 1)

        let remaining = try context.fetch(FetchDescriptor<Todo>())
        #expect(remaining.count == 4)
        #expect(remaining.contains { $0.id == older.id })
        #expect(remaining.contains { $0.id == distinct.id })
        #expect(remaining.contains { $0.id == repeatingToday.id })
        #expect(remaining.contains { $0.id == repeatingTomorrow.id })
    }

    @Test("合并导入按标题跳过同名项目与区域")
    func mergeImportSkipsSameTitleProjectAndArea() throws {
        let backupContainer = try ModelContainerFactory.makeInMemoryContainer()
        let backupContext = backupContainer.mainContext
        let backupArea = Area(title: "工作")
        backupContext.insert(backupArea)
        let backupProject = Project(title: "产品发布", area: backupArea)
        backupContext.insert(backupProject)
        let backupTodo = Todo(title: "写公告", project: backupProject, area: backupArea)
        backupContext.insert(backupTodo)
        try backupContext.save()

        let data = try ExportService.makeData(
            format: .json,
            areas: try backupContext.fetch(FetchDescriptor<Area>()),
            projects: try backupContext.fetch(FetchDescriptor<Project>()),
            tags: try backupContext.fetch(FetchDescriptor<Tally.Tag>()),
            todos: try backupContext.fetch(FetchDescriptor<Todo>())
        )

        let target = try ModelContainerFactory.makeInMemoryContainer()
        let targetContext = target.mainContext
        let existingArea = Area(title: "工作")
        targetContext.insert(existingArea)
        let existingProject = Project(title: "产品发布", area: existingArea)
        targetContext.insert(existingProject)
        try targetContext.save()

        let summary = try ImportService.importBackup(data: data, into: targetContext, mode: .merge)
        #expect(summary.areas == 0)
        #expect(summary.projects == 0)
        #expect(summary.todos == 1)
        #expect(try targetContext.fetch(FetchDescriptor<Area>()).count == 1)
        #expect(try targetContext.fetch(FetchDescriptor<Project>()).count == 1)

        let restored = try #require(try targetContext.fetch(FetchDescriptor<Todo>()).first)
        #expect(restored.project?.id == existingProject.id)
        #expect(restored.area?.id == existingArea.id)
    }

    @Test("重复清理合并同名项目与区域并保留任务归属")
    func duplicateCleanerMergesProjectsAndAreas() throws {
        let container = try ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext

        let areaOld = Area(title: "工作")
        areaOld.createdDate = Date(timeIntervalSince1970: 1_000)
        let areaNew = Area(title: "工作")
        areaNew.createdDate = Date(timeIntervalSince1970: 2_000)
        context.insert(areaOld)
        context.insert(areaNew)

        let projectOld = Project(title: "产品发布", area: areaOld)
        projectOld.createdDate = Date(timeIntervalSince1970: 1_000)
        let projectNew = Project(title: "产品发布", area: areaNew)
        projectNew.createdDate = Date(timeIntervalSince1970: 2_000)
        context.insert(projectOld)
        context.insert(projectNew)

        let todo = Todo(title: "写公告", project: projectNew, area: areaNew)
        context.insert(todo)
        try context.save()

        let preview = try DuplicateCleaner.preview(context: context)
        #expect(preview.removableAreas == 1)
        #expect(preview.removableProjects == 1)

        _ = try DuplicateCleaner.removeDuplicates(context: context)
        #expect(try context.fetch(FetchDescriptor<Area>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<Project>()).count == 1)

        let restored = try #require(try context.fetch(FetchDescriptor<Todo>()).first)
        #expect(restored.project?.id == projectOld.id)
        #expect(restored.area?.id == areaOld.id)
    }
}
