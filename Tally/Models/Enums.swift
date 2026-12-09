import Foundation

// MARK: - 任务状态

enum TodoStatus: Int, Codable, CaseIterable, Identifiable, Sendable {
    case open = 0
    case completed = 1
    case canceled = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .open: "未完成"
        case .completed: "已完成"
        case .canceled: "已取消"
        }
    }
}

// MARK: - 侧边栏的「何时」维度

enum WhenBucket: String, Codable, CaseIterable, Identifiable, Sendable {
    case inbox
    case today
    case upcoming
    case anytime
    case someday
    case logbook

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbox: "收件箱"
        case .today: "今天"
        case .upcoming: "即将"
        case .anytime: "随时"
        case .someday: "某天"
        case .logbook: "日志"
        }
    }

    var systemImage: String {
        switch self {
        case .inbox: "tray"
        case .today: "star"
        case .upcoming: "calendar"
        case .anytime: "square.stack.3d.up"
        case .someday: "archivebox"
        case .logbook: "checkmark.circle"
        }
    }

    /// 用户可以在收件箱里手动创建任务；日志是只读归档。
    var allowsQuickAdd: Bool {
        switch self {
        case .logbook, .upcoming, .someday: false
        default: true
        }
    }
}

// MARK: - 重复规则

struct RepeatRule: Codable, Hashable, Sendable {
    enum Unit: String, Codable, CaseIterable, Identifiable, Sendable {
        case day
        case week
        case month
        case year

        var id: String { rawValue }

        var title: String {
            switch self {
            case .day: "天"
            case .week: "周"
            case .month: "月"
            case .year: "年"
            }
        }
    }

    /// 下一次实例基于「完成日」还是「计划日」推算。Things 3 的核心语义。
    enum Anchor: String, Codable, CaseIterable, Identifiable, Sendable {
        case completionDate
        case scheduledDate

        var id: String { rawValue }

        var title: String {
            switch self {
            case .completionDate: "完成后"
            case .scheduledDate: "到期后"
            }
        }
    }

    var unit: Unit
    var interval: Int
    var anchor: Anchor

    init(unit: Unit, interval: Int = 1, anchor: Anchor = .scheduledDate) {
        self.unit = unit
        self.interval = max(1, interval)
        self.anchor = anchor
    }

    /// 生成下一次应排的日期。
    /// - Parameters:
    ///   - scheduledDate: 当前实例的计划日（可能为空）。
    ///   - completionDate: 当前实例实际完成时间。
    ///   - calendar: 日历，便于测试注入。
    func nextDate(from scheduledDate: Date?, completionDate: Date, calendar: Calendar = .current) -> Date {
        let base: Date
        switch anchor {
        case .completionDate:
            base = completionDate
        case .scheduledDate:
            base = scheduledDate ?? completionDate
        }

        let step = max(1, interval)
        switch unit {
        case .day:
            return calendar.date(byAdding: .day, value: step, to: base) ?? base
        case .week:
            return calendar.date(byAdding: .weekOfYear, value: step, to: base) ?? base
        case .month:
            return calendar.date(byAdding: .month, value: step, to: base) ?? base
        case .year:
            return calendar.date(byAdding: .year, value: step, to: base) ?? base
        }
    }

    var summary: String {
        let every = interval == 1 ? "每\(unit.title)" : "每 \(interval) \(unit.title)"
        switch anchor {
        case .completionDate: return "\(every)（完成后）"
        case .scheduledDate: return "\(every)（到期后）"
        }
    }
}

// MARK: - 侧边栏选中项

enum SidebarSelection: Hashable, Codable {
    case bucket(WhenBucket)
    case allTasks
    case project(UUID)
    case area(UUID)
    case tag(UUID)
}

// MARK: - 排序工具

enum SortHelper {
    /// 在相邻两个排序值之间取中值，保证插入不重排全表。
    static func midpoint(between lower: Double?, and upper: Double?) -> Double {
        switch (lower, upper) {
        case let (l?, u?): return (l + u) / 2
        case let (l?, nil): return l + 1
        case let (nil, u?): return u - 1
        case (nil, nil): return 0
        }
    }
}
