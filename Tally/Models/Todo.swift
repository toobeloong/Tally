import Foundation
import SwiftData

/// 待办事项。字段设计刻意遵循 CloudKit 镜像约束：
/// - 所有非可选属性都带默认值
/// - 一对一关系全部为 optional
/// - 不使用 @Attribute(.unique)
@Model
final class Todo {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var statusRaw: Int = TodoStatus.open.rawValue

    var createdDate: Date = Date.now
    var modifiedDate: Date = Date.now
    var completedDate: Date?

    /// 计划日：决定「今天 / 即将」。
    var whenDate: Date?
    /// 截止日：可独立于计划日存在。
    var deadline: Date?
    /// 手动标记为「某天」。
    var isSomeday: Bool = false
    /// 手动标记为「已延迟」，用于在今日视图中隐藏。
    var isDeferred: Bool = false

    var sortOrder: Double = 0

    /// 重复规则以 JSON Data 存储，避免 CloudKit 对自定义 Codable 类型的限制。
    var repeatRuleData: Data?
    /// 同一条重复链共享的标识，便于统计与追溯。
    var repeatSeriesID: UUID?

    var reminderDate: Date?

    // MARK: 关系

    var project: Project?
    var area: Area?

    @Relationship(deleteRule: .cascade, inverse: \ChecklistItem.todo)
    var checklist: [ChecklistItem] = []

    @Relationship(inverse: \Tag.todos)
    var tags: [Tag] = []

    // MARK: 生命周期

    init(
        title: String,
        notes: String = "",
        whenDate: Date? = nil,
        deadline: Date? = nil,
        project: Project? = nil,
        area: Area? = nil,
        isSomeday: Bool = false,
        sortOrder: Double = 0
    ) {
        self.title = title
        self.notes = notes
        self.whenDate = whenDate
        self.deadline = deadline
        self.project = project
        self.area = area
        self.isSomeday = isSomeday
        self.sortOrder = sortOrder
        self.createdDate = .now
        self.modifiedDate = .now
    }

    // MARK: 派生状态

    var status: TodoStatus {
        get { TodoStatus(rawValue: statusRaw) ?? .open }
        set {
            statusRaw = newValue.rawValue
            modifiedDate = .now
        }
    }

    var isCompleted: Bool { status == .completed }
    var isOpen: Bool { status == .open }

    var repeatRule: RepeatRule? {
        get {
            guard let repeatRuleData else { return nil }
            return try? JSONDecoder().decode(RepeatRule.self, from: repeatRuleData)
        }
        set {
            repeatRuleData = newValue.flatMap { try? JSONEncoder().encode($0) }
            modifiedDate = .now
        }
    }

    /// 是否属于「收件箱」：没有任何归类。
    var isInInbox: Bool {
        project == nil && area == nil && whenDate == nil && !isSomeday
    }

    var checklistProgress: Double {
        let active = activeChecklist
        guard !active.isEmpty else { return 0 }
        let done = active.filter(\.isDone).count
        return Double(done) / Double(active.count)
    }

    /// 未取消的清单项（参与进度与待办）。
    var activeChecklist: [ChecklistItem] {
        checklist.filter { $0.cancelledDate == nil }
    }

    /// 已取消的清单项（保留记录，不参与进度）。
    var cancelledChecklist: [ChecklistItem] {
        checklist.filter { $0.cancelledDate != nil }
    }

    // MARK: 分桶

    /// 判定任务归属的侧边栏维度。纯函数，便于单测。
    func bucket(now: Date = .now, calendar: Calendar = .current) -> WhenBucket {
        guard status == .open else { return .logbook }
        if isSomeday { return .someday }
        if isDeferred { return .someday }

        if let whenDate {
            let startOfToday = calendar.startOfDay(for: now)
            if whenDate < startOfToday { return .today }
            if calendar.isDate(whenDate, inSameDayAs: now) { return .today }
            return .upcoming
        }

        if let deadline, deadline < calendar.startOfDay(for: now) {
            return .today
        }

        if isInInbox { return .inbox }
        return .anytime
    }

    /// 是否在指定时间点「今天」需要出现。
    func isDueToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard status == .open else { return false }
        if isDeferred { return false }
        if let whenDate {
            return whenDate < calendar.startOfDay(for: now) || calendar.isDate(whenDate, inSameDayAs: now)
        }
        if let deadline {
            return deadline < calendar.startOfDay(for: now) || calendar.isDate(deadline, inSameDayAs: now)
        }
        return false
    }

    /// 是否已完成超过 `days` 天，应按「自动隐藏已完成」从列表中移除。
    /// 未完成或缺少完成日期的任务永不隐藏。纯函数，便于单测。
    func isHiddenCompleted(days: Int, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard status == .completed, let completedDate else { return false }
        guard let cutoff = calendar.date(byAdding: .day, value: -max(days, 0), to: now) else { return false }
        return completedDate < cutoff
    }
}
