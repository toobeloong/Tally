import Foundation

/// 统计服务：纯函数，接受 `[Todo]` 与日历，输出 UI 所需的全部统计值。
/// 不依赖 SwiftData 上下文，可在主线程之外对传入的快照做单测。
enum StatisticsService {

    // MARK: - 值类型

    struct DailyCompletion: Identifiable, Hashable {
        let date: Date
        let count: Int

        var id: Date { date }
    }

    struct CategorySlice: Identifiable, Hashable {
        let name: String
        let count: Int
        let colorHex: String

        var id: String { name }
    }

    struct StatisticsSnapshot: Hashable {
        let totalTodos: Int
        let openTodos: Int
        let completedTodos: Int
        let canceledTodos: Int
        let completionRate: Double
        let completedToday: Int
        let completedThisWeek: Int
        let currentStreak: Int
        let longestStreak: Int
        let dailyCompletions: [DailyCompletion]
        let projectSlices: [CategorySlice]
        let tagSlices: [CategorySlice]
    }

    // MARK: - 入口

    static func makeSnapshot(
        todos: [Todo],
        calendar: Calendar = .current,
        now: Date = .now,
        trendDays: Int = 30
    ) -> StatisticsSnapshot {
        let total = todos.count
        let open = todos.filter { $0.status == .open }.count
        let completed = todos.filter { $0.status == .completed }.count
        let canceled = todos.filter { $0.status == .canceled }.count

        let rate: Double = total == 0 ? 0 : Double(completed) / Double(total)

        let startOfToday = calendar.startOfDay(for: now)
        let completedDates = todos
            .compactMap { $0.completedDate }
            .map { calendar.startOfDay(for: $0) }

        let completedToday = completedDates.filter { $0 == startOfToday }.count

        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now) ?? DateInterval(start: startOfToday, duration: 0)
        let completedThisWeek = completedDates.filter { weekInterval.contains($0) }.count

        let current = currentStreak(from: completedDates, today: startOfToday, calendar: calendar)
        let longest = longestStreak(from: completedDates, calendar: calendar)

        let daily = dailyCompletions(
            from: completedDates,
            today: startOfToday,
            calendar: calendar,
            trendDays: max(1, trendDays)
        )

        let projects = projectSlices(from: todos)
        let tags = tagSlices(from: todos)

        return StatisticsSnapshot(
            totalTodos: total,
            openTodos: open,
            completedTodos: completed,
            canceledTodos: canceled,
            completionRate: rate,
            completedToday: completedToday,
            completedThisWeek: completedThisWeek,
            currentStreak: current,
            longestStreak: longest,
            dailyCompletions: daily,
            projectSlices: projects,
            tagSlices: tags
        )
    }

    // MARK: - 连续天数

    /// 当前连续：从今天起向前回溯，遇到有完成记录的日期就 +1，遇到空缺即停。
    /// 边界：如果今天还没有完成记录，则从昨天开始回溯——
    /// 这样「今天刚完成」和「今天还没完成但昨天完成了」都能正确反映当前连续状态。
    private static func currentStreak(
        from completedDays: [Date],
        today: Date,
        calendar: Calendar
    ) -> Int {
        let daySet = Set(completedDays)
        var cursor = today
        if !daySet.contains(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }
        var streak = 0
        while daySet.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    /// 最长连续：把所有完成日排序后，扫描连续日期段，取最长的一段。
    private static func longestStreak(from completedDays: [Date], calendar: Calendar) -> Int {
        let sorted = completedDays.sorted()
        guard !sorted.isEmpty else { return 0 }
        var longest = 1
        var current = 1
        for index in 1..<sorted.count {
            let prev = sorted[index - 1]
            let curr = sorted[index]
            if let next = calendar.date(byAdding: .day, value: 1, to: prev), next == curr {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }

    // MARK: - 趋势

    private static func dailyCompletions(
        from completedDays: [Date],
        today: Date,
        calendar: Calendar,
        trendDays: Int
    ) -> [DailyCompletion] {
        let counts = completedDays.reduce(into: [Date: Int]()) { acc, day in
            acc[day, default: 0] += 1
        }

        guard let windowStart = calendar.date(byAdding: .day, value: -(trendDays - 1), to: today) else {
            return []
        }

        var result: [DailyCompletion] = []
        var cursor = windowStart
        for _ in 0..<trendDays {
            result.append(DailyCompletion(date: cursor, count: counts[cursor] ?? 0))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    // MARK: - 项目分布

    private static func projectSlices(from todos: [Todo]) -> [CategorySlice] {
        var counts: [String: (count: Int, color: String)] = [:]
        for todo in todos {
            let name = todo.project?.title ?? "未归类"
            let color = todo.project?.colorHex ?? "#8E8E93"
            counts[name, default: (0, color)].count += 1
            counts[name]?.color = color
        }
        return counts
            .map { CategorySlice(name: $0.key, count: $0.value.count, colorHex: $0.value.color) }
            .sorted { $0.count > $1.count }
    }

    // MARK: - 标签分布

    private static func tagSlices(from todos: [Todo]) -> [CategorySlice] {
        var counts: [String: (count: Int, color: String)] = [:]
        for todo in todos {
            for tag in todo.tags {
                counts[tag.title, default: (0, tag.colorHex)].count += 1
                counts[tag.title]?.color = tag.colorHex
            }
        }
        return Array(
            counts
                .map { CategorySlice(name: $0.key, count: $0.value.count, colorHex: $0.value.color) }
                .sorted { $0.count > $1.count }
                .prefix(8)
        )
    }
}
