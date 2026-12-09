import Foundation
import SwiftData

@MainActor
enum DemoData {
    private static let hasSeededKey = "FlowTask.hasSeededDemoData"

    /// 演示数据只在应用首次启动（库为空且从未播种过）时注入一次。
    /// 之后即使库为空也不重建，避免数据意外丢失时被演示数据掩盖。
    static func seedIfNeeded(context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: hasSeededKey) else { return }
        if isEmpty(context: context) {
            seed(context: context)
        }
        defaults.set(true, forKey: hasSeededKey)
    }

    static func inheritProjectAreasIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<Todo>(predicate: #Predicate { $0.area == nil })
        guard let todos = try? context.fetch(descriptor) else { return }
        var changed = false
        for todo in todos {
            if let inherited = todo.project?.area {
                todo.area = inherited
                changed = true
            }
        }
        if changed {
            try? context.save()
        }
    }

    static func isEmpty(context: ModelContext) -> Bool {
        var descriptor = FetchDescriptor<Todo>()
        descriptor.fetchLimit = 1
        return ((try? context.fetch(descriptor)) ?? []).isEmpty
    }

    static func seed(context: ModelContext) {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
        let inThreeDays = calendar.date(byAdding: .day, value: 3, to: startOfToday) ?? startOfToday
        let lastWeek = calendar.date(byAdding: .day, value: -7, to: startOfToday) ?? startOfToday
        let yesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday

        // 标签
        let urgent = Tag(title: "紧急", colorHex: "#FF3B30", sortOrder: 0)
        let deepWork = Tag(title: "深度工作", colorHex: "#5856D6", sortOrder: 1)
        let errand = Tag(title: "杂事", colorHex: "#8E8E93", sortOrder: 2)
        let reading = Tag(title: "阅读", colorHex: "#34C759", sortOrder: 3)
        [urgent, deepWork, errand, reading].forEach(context.insert)

        // 区域
        let work = Area(title: "工作", sortOrder: 0)
        let life = Area(title: "个人生活", sortOrder: 1)
        let learning = Area(title: "学习成长", sortOrder: 2)
        [work, life, learning].forEach(context.insert)

        // 项目
        let launch = Project(title: "产品发布", notes: "把 1.0 版本推到 App Store。", colorHex: "#2D7AF9", area: work, sortOrder: 0)
        let landing = Project(title: "落地页", colorHex: "#5E5CE6", area: work, sortOrder: 0)
        let growth = Project(title: "增长实验", notes: "验证三个获客渠道。", colorHex: "#FF9500", area: work, sortOrder: 1)
        let home = Project(title: "搬家准备", colorHex: "#34C759", area: life, sortOrder: 2)
        let readingPlan = Project(title: "年度阅读计划", colorHex: "#AF52DE", area: learning, sortOrder: 3)
        [launch, landing, growth, home, readingPlan].forEach(context.insert)
        landing.parent = launch

        // 是否已完成的任务
        let done1 = Todo(title: "确定发布范围", notes: "锁定 1.0 的功能清单。", project: launch, sortOrder: 0)
        done1.status = .completed
        done1.completedDate = lastWeek
        done1.tags = [deepWork]

        let done2 = Todo(title: "整理搬家纸箱", project: home, sortOrder: 0)
        done2.status = .completed
        done2.completedDate = yesterday

        let done3 = Todo(title: "读完《深度工作》第 3 章", project: readingPlan, sortOrder: 0)
        done3.status = .completed
        done3.completedDate = calendar.date(byAdding: .day, value: -3, to: startOfToday) ?? startOfToday
        done3.tags = [reading]

        let done4 = Todo(title: "梳理竞品定价", project: growth, sortOrder: 0)
        done4.status = .completed
        done4.completedDate = calendar.date(byAdding: .day, value: -2, to: startOfToday) ?? startOfToday

        [done1, done2, done3, done4].forEach(context.insert)

        // 今天
        let today1 = Todo(title: "写完发布公告草稿", notes: "重点是三个核心卖点。", whenDate: startOfToday, deadline: startOfToday, project: launch, sortOrder: 0)
        today1.tags = [urgent, deepWork]
        let step1 = ChecklistItem(title: "列出卖点", isDone: true, sortOrder: 0, todo: today1)
        let step2 = ChecklistItem(title: "写第一段", isDone: false, sortOrder: 1, todo: today1)
        let step3 = ChecklistItem(title: "配图", isDone: false, sortOrder: 2, todo: today1)
        [step1, step2, step3].forEach(context.insert)
        today1.checklist = [step1, step2, step3]

        let today2 = Todo(title: "和设计确认启动图", whenDate: startOfToday, project: landing, sortOrder: 1)
        today2.tags = [urgent]

        let today3 = Todo(title: "给房东回电话确认交房时间", whenDate: startOfToday, project: home, sortOrder: 2)
        today3.tags = [errand]

        let today4 = Todo(title: "晨间 30 分钟阅读", whenDate: startOfToday, sortOrder: 3)
        today4.tags = [reading]

        [today1, today2, today3, today4].forEach(context.insert)

        // 即将
        let upcoming1 = Todo(title: "提交 App Store 审核", whenDate: inThreeDays, deadline: inThreeDays, project: launch, sortOrder: 0)
        let upcoming2 = Todo(title: "预约搬家公司", whenDate: tomorrow, project: home, sortOrder: 1)
        let upcoming3 = Todo(title: "周报汇总", whenDate: tomorrow, project: growth, sortOrder: 2)
        upcoming3.repeatRule = RepeatRule(unit: .week, interval: 1, anchor: .scheduledDate)
        upcoming3.repeatSeriesID = UUID()
        [upcoming1, upcoming2, upcoming3].forEach(context.insert)

        // 随时
        let anytime1 = Todo(title: "整理增长实验的数据看板", project: growth, sortOrder: 0)
        let anytime2 = Todo(title: "替换客厅的灯泡", project: home, sortOrder: 1)
        let anytime3 = Todo(title: "写一篇关于任务管理的文章", area: learning, sortOrder: 2)
        [anytime1, anytime2, anytime3].forEach(context.insert)

        // 某天
        let someday1 = Todo(title: "学做手冲咖啡", isSomeday: true, sortOrder: 0)
        let someday2 = Todo(title: "规划一次北海道旅行", isSomeday: true, sortOrder: 1)
        [someday1, someday2].forEach(context.insert)

        // 收件箱
        let inbox1 = Todo(title: "研究一下 SwiftData 的迁移策略", sortOrder: 0)
        let inbox2 = Todo(title: "买一个机械键盘", sortOrder: 1)
        [inbox1, inbox2].forEach(context.insert)

        try? context.save()
    }
}
