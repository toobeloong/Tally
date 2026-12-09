import SwiftUI
import SwiftData

struct TodoBatchBar: View {
    var todos: [Todo]
    @Binding var selectedIDs: Set<UUID>

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rowAnimation: Animation {
        reduceMotion ? .default : .spring(response: 0.35, dampingFraction: 0.85)
    }

    private var selectedTodos: [Todo] {
        todos.filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        if selectedIDs.count > 1 {
            HStack(spacing: 14) {
                Text("已选 \(selectedIDs.count) 项")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(selectedIDs.count)))
                    .animation(reduceMotion ? nil : .snappy, value: selectedIDs.count)
                Spacer()
                BatchBarButton("完成") { completeSelected() }
                BatchBarButton("移到今天") { moveSelectedToToday() }
                BatchBarButton("删除", role: .destructive) { deleteSelected() }
            }
            .font(Theme.captionFont)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.bar)
            .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func completeSelected() {
        withAnimation(rowAnimation) {
            for todo in selectedTodos where todo.isOpen {
                CompletionEngine.complete(todo, in: modelContext)
            }
        }
        try? modelContext.save()
        withAnimation(rowAnimation) {
            selectedIDs = []
        }
    }

    private func moveSelectedToToday() {
        let today = Calendar.current.startOfDay(for: .now)
        withAnimation(rowAnimation) {
            for todo in selectedTodos {
                todo.whenDate = today
                todo.isSomeday = false
                todo.isDeferred = false
                todo.modifiedDate = .now
            }
        }
        try? modelContext.save()
        withAnimation(rowAnimation) {
            selectedIDs = []
        }
    }

    private func deleteSelected() {
        withAnimation(rowAnimation) {
            for todo in selectedTodos {
                modelContext.delete(todo)
            }
        }
        try? modelContext.save()
        withAnimation(rowAnimation) {
            selectedIDs = []
        }
    }
}

private struct BatchBarButton: View {
    var title: String
    var role: ButtonRole? = nil
    var action: () -> Void

    @State private var pressing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(title, role: role, action: action)
            .scaleEffect(pressing && !reduceMotion ? 0.94 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressing)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in pressing = true }
                    .onEnded { _ in pressing = false }
            )
    }
}
