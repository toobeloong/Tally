import AppIntents
import Foundation
import SwiftData

struct AddTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "添加任务"
    static let description = IntentDescription("把一条新任务加入 Tally 收件箱。")

    @Parameter(title: "标题")
    var title: String

    @Parameter(title: "加入今天", default: false)
    var addToToday: Bool

    init() {}

    init(title: String, addToToday: Bool = false) {
        self.title = title
        self.addToToday = addToToday
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $title.needsValueError("请提供任务标题")
        }

        let context = ModelContext(ModelContainerFactory.shared)
        let descriptor = FetchDescriptor<Todo>(sortBy: [SortDescriptor(\.sortOrder, order: .reverse)])
        let highest = try context.fetch(descriptor).first?.sortOrder ?? 0

        let todo = Todo(title: trimmed, sortOrder: highest + 1)
        if addToToday {
            todo.whenDate = Calendar.current.startOfDay(for: .now)
        }
        context.insert(todo)
        try context.save()

        return .result(value: trimmed)
    }
}

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "查看今天"
    static let description = IntentDescription("打开 Tally 并回到今天。")
    static let openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        .result()
    }
}

struct TallyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTodoIntent(),
            phrases: [
                "用 \(.applicationName) 添加任务",
                "在 \(.applicationName) 里记一件事"
            ],
            shortTitle: "添加任务",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: OpenTodayIntent(),
            phrases: ["用 \(.applicationName) 查看今天"],
            shortTitle: "查看今天",
            systemImageName: "star.fill"
        )
    }
}
