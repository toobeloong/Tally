import SwiftUI
import SwiftData

struct QuickEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Project.sortOrder) private var projects: [Project]
    @Query(sort: \Area.sortOrder) private var areas: [Area]
    @Query(sort: [SortDescriptor(\Todo.sortOrder)]) private var allTodos: [Todo]

    @State private var title = ""
    @State private var notes = ""
    @State private var hasAppeared = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建任务")
                .font(Theme.contentTitleFont)

            TextField("要做什么？", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .focused($titleFocused)

            Divider()

            TextField("备注（可选）", text: $notes, axis: .vertical)
                .textFieldStyle(.plain)
                .font(Theme.captionFont)
                .lineLimit(2...5)

            HStack {
                Text(targetDescription)
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                Spacer()
                PressableButton("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                PressableButton("添加") { add() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(minWidth: 420, minHeight: 190)
        .opacity(hasAppeared || reduceMotion ? 1 : 0)
        .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.97, anchor: .center)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: hasAppeared)
        .onAppear {
            titleFocused = true
            if !hasAppeared { hasAppeared = true }
        }
    }

    private var targetDescription: String {
        switch appState.activeSelection {
        case .bucket(let bucket):
            return "将添加到「\(bucket.title)」"
        case .project(let id):
            return "将添加到项目「\(projects.first { $0.id == id }?.title ?? "")」"
        case .area(let id):
            return "将添加到区域「\(areas.first { $0.id == id }?.title ?? "")」"
        case .tag:
            return "将添加到当前标签视图"
        case .allTasks:
            return "将添加到收件箱"
        }
    }

    private func add() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let todo = Todo(title: trimmed, notes: notes)
        let calendar = Calendar.current

        switch appState.activeSelection {
        case .bucket(.today):
            todo.whenDate = calendar.startOfDay(for: .now)
        case .bucket(.someday):
            todo.isSomeday = true
        case .project(let id):
            let project = projects.first { $0.id == id }
            todo.project = project
            todo.area = project?.area
        case .area(let id):
            todo.area = areas.first { $0.id == id }
        case .tag:
            todo.isSomeday = false
        default:
            break
        }

        todo.sortOrder = (allTodos.filter { !$0.isCompleted }.map(\.sortOrder).min() ?? 1) - 1
        context.insert(todo)
        try? context.save()

        title = ""
        notes = ""
        dismiss()
    }
}

private struct PressableButton: View {
    var title: String
    var action: () -> Void

    @State private var pressing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: action)
            .scaleEffect(pressing && !reduceMotion ? 0.95 : 1.0)
            .opacity(pressing && !reduceMotion ? 0.85 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressing)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in pressing = true }
                    .onEnded { _ in pressing = false }
            )
    }
}
