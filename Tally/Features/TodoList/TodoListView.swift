import SwiftUI
import SwiftData

struct TodoListView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: [SortDescriptor(\Todo.sortOrder), SortDescriptor(\Todo.createdDate)])
    private var allTodos: [Todo]

    @Query private var projects: [Project]
    @Query private var areas: [Area]
    @Query private var tags: [Tag]

    private var rowTransition: AnyTransition {
        reduceMotion ? .identity : .asymmetric(
            insertion: .opacity.combined(with: .move(edge: .top)),
            removal: .opacity
        )
    }

    private var rowAnimation: Animation {
        reduceMotion ? .default : .spring(response: 0.35, dampingFraction: 0.85)
    }

    var body: some View {
        Group {
            if !appState.isSearching, let area = selectedArea {
                AreaOverviewView(area: area)
            } else if !appState.isSearching, let project = selectedProject {
                AreaOverviewView(project: project)
            } else {
                standardList
            }
        }
        .navigationTitle(navigationTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onChange(of: appState.activeSelection) { _, _ in
            withAnimation(rowAnimation) {
                appState.selectedTodoIDs = []
                appState.selectedTodoID = nil
            }
        }
    }

    private var standardList: some View {
        @Bindable var state = appState

        return List(selection: $state.selectedTodoIDs) {
            if visibleTodos.isEmpty {
                Section {
                    emptyState
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96)))
                } header: {
                    listHeader
                }
            } else {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    Section {
                        ForEach(group.todos) { todo in
                            TodoRow(
                                todo: todo,
                                searchQuery: appState.isSearching ? searchText : "",
                                onToggle: { toggle(todo) }
                            )
                            .tag(todo.id)
                            .transition(rowTransition)
                            .contextMenu { contextMenu(for: todo) }
                        }
                        .onDelete { offsets in
                            delete(offsets, in: group.todos)
                        }
                        .onMove { offsets, destination in
                            move(offsets, to: destination, in: group.todos)
                        }
                    } header: {
                        sectionHeader(index: index, group: group)
                    }
                }
            }
        }
        .listStyle(.inset)
        .id(appState.activeSelection)
        .onChange(of: appState.selectedTodoIDs) { _, ids in
            withAnimation(rowAnimation) {
                appState.selectedTodoID = ids.count == 1 ? ids.first : nil
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                HiddenCompletedHint(hiddenCount: hiddenCompletedCount) {
                    withAnimation(rowAnimation) {
                        appState.showAllCompleted.toggle()
                    }
                }
                TodoBatchBar(todos: allTodos, selectedIDs: $state.selectedTodoIDs)
            }
        }
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
            }
            ToolbarItem(placement: .bottomBar) {
                Button {
                    appState.showingQuickEntry = true
                } label: {
                    Label("新建任务", systemImage: "plus.circle.fill")
                }
                Spacer()
            }
            #endif
        }
    }

    private struct TodoGroup: Identifiable {
        let id: String
        let date: Date?
        let todos: [Todo]

        var title: String? {
            guard let date else { return nil }
            let calendar = Calendar.current
            if calendar.isDateInToday(date) { return "今天" }
            if calendar.isDateInTomorrow(date) { return "明天" }
            if calendar.isDateInYesterday(date) { return "昨天" }
            return date.formatted(.dateTime.month(.wide).day().weekday(.wide))
        }
    }

    private var groups: [TodoGroup] {
        let list = visibleTodos
        guard !appState.isSearching, case .bucket(.upcoming) = appState.activeSelection else {
            return [TodoGroup(id: "all", date: nil, todos: list)]
        }

        let calendar = Calendar.current
        let grouped = Dictionary(grouping: list) { todo in
            calendar.startOfDay(for: todo.whenDate ?? todo.deadline ?? .distantFuture)
        }
        return grouped
            .sorted { $0.key < $1.key }
            .map { TodoGroup(id: ISO8601DateFormatter().string(from: $0.key), date: $0.key, todos: $0.value) }
    }

    private var searchText: String {
        appState.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private func sectionHeader(index: Int, group: TodoGroup) -> some View {
        if index == 0 {
            listHeader
        } else if let title = group.title {
            Text(title)
                .font(Theme.microFont.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(nil)
                .padding(.top, 4)
        }
    }

    // MARK: - 层级

    private var selectedArea: Area? {
        guard case .area(let id) = appState.activeSelection else { return nil }
        return areas.first { $0.id == id }
    }

    private var selectedProject: Project? {
        guard case .project(let id) = appState.activeSelection else { return nil }
        return projects.first { $0.id == id }
    }

    // MARK: - 头部

    @ViewBuilder
    private var listHeader: some View {
        HStack(spacing: 6) {
            Text(navigationTitle)
                .font(Theme.contentTitleFont)
                .foregroundStyle(.primary)
            Text("\(visibleTodos.count)")
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(visibleTodos.count)))
                .animation(reduceMotion ? nil : .snappy, value: visibleTodos.count)
        }
        .textCase(nil)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: emptyIcon)
                .font(.system(size: 22))
                .foregroundStyle(.tertiary)
            Text(emptyTitle)
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .listRowSeparator(.hidden)
    }

    // MARK: - 数据

    private var baseTodos: [Todo] {
        switch appState.activeSelection {
        case .bucket(let bucket):
            return allTodos.filter { $0.bucket() == bucket }
        case .allTasks:
            return allTodos.filter(\.isOpen)
        case .project(let id):
            return allTodos.filter { $0.project?.id == id }
        case .area(let id):
            return allTodos.filter { $0.area?.id == id || $0.project?.area?.id == id }
        case .tag(let id):
            return allTodos.filter { todo in todo.tags.contains { $0.id == id } }
        }
    }

    private var hiddenCompletedCount: Int {
        guard !appState.isSearching, appState.hideCompletedEnabled else { return 0 }
        return baseTodos.filter { $0.isHiddenCompleted(days: appState.hideCompletedDays) }.count
    }

    private var visibleTodos: [Todo] {
        if appState.isSearching {
            return sorted(searchResults)
        }
        return sorted(baseTodos.filter { !appState.hidesCompleted($0) })
    }

    private var searchResults: [Todo] {
        let query = searchText.lowercased()
        guard !query.isEmpty else { return [] }
        return allTodos.filter { todo in
            todo.title.lowercased().contains(query)
                || todo.notes.lowercased().contains(query)
                || (todo.project?.title.lowercased().contains(query) ?? false)
                || (todo.area?.title.lowercased().contains(query) ?? false)
                || todo.tags.contains { $0.title.lowercased().contains(query) }
        }
    }

    private func sorted(_ list: [Todo]) -> [Todo] {
        if case .bucket(.logbook) = appState.activeSelection {
            return list.sorted {
                ($0.completedDate ?? .distantPast) > ($1.completedDate ?? .distantPast)
            }
        }
        return list.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            return lhs.createdDate < rhs.createdDate
        }
    }

    private var navigationTitle: String {
        if appState.isSearching { return "搜索" }
        switch appState.activeSelection {
        case .bucket(let bucket):
            return bucket.title
        case .allTasks:
            return "全部任务"
        case .project(let id):
            return projects.first { $0.id == id }?.title ?? "项目"
        case .area(let id):
            return areas.first { $0.id == id }?.title ?? "区域"
        case .tag(let id):
            return tags.first { $0.id == id }?.title ?? "标签"
        }
    }

    private var emptyIcon: String {
        if appState.isSearching { return "magnifyingglass" }
        switch appState.activeSelection {
        case .bucket(let bucket): return bucket.systemImage
        default: return "checklist"
        }
    }

    private var emptyTitle: String {
        if appState.isSearching { return "没有匹配的任务" }
        if hiddenCompletedCount > 0 { return "较早完成的任务已自动隐藏" }
        switch appState.activeSelection {
        case .bucket(.logbook): return "还没有完成的任务"
        case .bucket(.today): return "今天没有安排了"
        case .bucket(.inbox): return "收件箱是空的"
        case .bucket(.upcoming): return "近期没有计划"
        default: return "这里还没有任务"
        }
    }

    // MARK: - 操作

    private func toggle(_ todo: Todo) {
        withAnimation(rowAnimation) {
            if todo.isCompleted {
                CompletionEngine.uncomplete(todo)
            } else {
                CompletionEngine.complete(todo, in: context)
            }
        }
        try? context.save()
    }

    private func delete(_ offsets: IndexSet, in list: [Todo]) {
        withAnimation(rowAnimation) {
            for todo in offsets.map({ list[$0] }) {
                context.delete(todo)
            }
        }
        try? context.save()
    }

    private func move(_ offsets: IndexSet, to destination: Int, in list: [Todo]) {
        guard !appState.isSearching else { return }
        var reordered = list
        reordered.move(fromOffsets: offsets, toOffset: destination)
        withAnimation(rowAnimation) {
            for (index, todo) in reordered.enumerated() {
                todo.sortOrder = Double(index)
                todo.modifiedDate = .now
            }
        }
        try? context.save()
    }

    @ViewBuilder
    private func contextMenu(for todo: Todo) -> some View {
        Button(todo.isCompleted ? "标记为未完成" : "完成") {
            toggle(todo)
        }
        Button("移到今天") {
            withAnimation(rowAnimation) {
                todo.whenDate = Calendar.current.startOfDay(for: .now)
                todo.isSomeday = false
                todo.isDeferred = false
            }
            try? context.save()
        }
        Button("移到某天") {
            withAnimation(rowAnimation) {
                todo.isSomeday = true
                todo.whenDate = nil
            }
            try? context.save()
        }
        TodoMoveMenu(todo: todo)
        Divider()
        Button("删除", role: .destructive) {
            withAnimation(rowAnimation) {
                context.delete(todo)
            }
            try? context.save()
        }
    }
}
