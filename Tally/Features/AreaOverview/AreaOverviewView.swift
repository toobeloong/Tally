import SwiftUI
import SwiftData

enum AreaViewStyle: String, CaseIterable, Identifiable {
    case list
    case cards

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: "列表"
        case .cards: "卡片"
        }
    }

    var systemImage: String {
        switch self {
        case .list: "list.bullet"
        case .cards: "square.grid.2x2"
        }
    }

    static let storageKey = "FlowTask.areaViewStyle"
}

struct AreaOverviewView: View {
    private let area: Area?
    private let project: Project?

    init(area: Area) {
        self.area = area
        self.project = nil
    }

    init(project: Project) {
        self.area = nil
        self.project = project
    }

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: [SortDescriptor(\Todo.sortOrder), SortDescriptor(\Todo.createdDate)])
    private var allTodos: [Todo]
    @Query private var projects: [Project]

    @AppStorage(AreaViewStyle.storageKey) private var styleRaw: String = AreaViewStyle.list.rawValue
    @State private var collapsedProjectIDs: Set<UUID> = []
    @State private var dropTargetProjectID: UUID?
    @State private var newProjectContext: NewProjectContext?
    @State private var notesTarget: Project?

    private struct NewProjectContext: Identifiable {
        let id = UUID()
        let parent: Project?
    }

    private var isAreaMode: Bool {
        area != nil
    }

    private var style: AreaViewStyle {
        AreaViewStyle(rawValue: styleRaw) ?? .list
    }

    private var styleBinding: Binding<AreaViewStyle> {
        Binding(
            get: { style },
            set: { styleRaw = $0.rawValue }
        )
    }

    private var outlineAnimation: Animation {
        reduceMotion ? .default : .snappy(duration: 0.22)
    }

    var body: some View {
        @Bindable var state = appState

        Group {
            if style == .list || !isAreaMode {
                listMode(state: $state)
            } else {
                cardMode
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    newProjectContext = NewProjectContext(parent: nil)
                } label: {
                    Label(isAreaMode ? "新建项目" : "新建子项目", systemImage: "folder.badge.plus")
                }
                .help(isAreaMode ? "新建项目" : "新建子项目")
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    appState.showingQuickEntry = true
                } label: {
                    Label("新建任务", systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: [.command])
                .help("新建任务")
            }
            if isAreaMode {
                ToolbarItem(placement: .primaryAction) {
                    Picker("视图", selection: styleBinding) {
                        ForEach(AreaViewStyle.allCases) { option in
                            Image(systemName: option.systemImage)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .help("切换列表 / 卡片")
                }
            }
        }
        .sheet(item: $newProjectContext) { target in
            NameEditorSheet(
                title: isAreaMode && target.parent == nil ? "新建项目" : "新建子项目",
                placeholder: isAreaMode && target.parent == nil ? "项目名称" : "子项目名称"
            ) { name in
                createProject(named: name, parent: target.parent)
            }
        }
        .sheet(item: $notesTarget) { project in
            ProjectNotesSheet(project: project)
        }
    }

    // MARK: - 列表模式

    @ViewBuilder
    private func listMode(state: Bindable<AppState>) -> some View {
        List(selection: state.selectedTodoIDs) {
            if isAreaMode {
                directTasksSection(depth: 0)
                projectsOutline
            } else {
                projectNotesSection
                projectsOutline
                directTasksSection(depth: 1)
            }

            if rootProjects.isEmpty && directTodos.isEmpty {
                emptyState
            }
        }
        .listStyle(.inset)
        .onChange(of: appState.selectedTodoIDs) { _, ids in
            withAnimation(outlineAnimation) {
                appState.selectedTodoID = ids.count == 1 ? ids.first : nil
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                HiddenCompletedHint(hiddenCount: hiddenCompletedCount) {
                    withAnimation(outlineAnimation) {
                        appState.showAllCompleted.toggle()
                    }
                }
                if !isAreaMode {
                    TodoBatchBar(todos: allTodos, selectedIDs: state.selectedTodoIDs)
                }
            }
        }
    }

    @ViewBuilder
    private var projectsOutline: some View {
        ForEach(rootProjects) { project in
            projectOutline(project, depth: 0)
        }
    }

    @ViewBuilder
    private var projectNotesSection: some View {
        if let project {
            Section {
                Button {
                    notesTarget = project
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "text.alignleft")
                            .font(Theme.microFont)
                            .foregroundStyle(.tertiary)
                            .padding(.top, 2)
                        if project.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("添加项目备注说明…")
                                .font(Theme.captionFont)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(project.notes)
                                .font(Theme.captionFont)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(4)
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
            }
        }
    }

    @ViewBuilder
    private func directTasksSection(depth: Int) -> some View {
        if !directTodos.isEmpty {
            if !rootProjects.isEmpty {
                inlineSectionLabel("直接任务", depth: depth)
            }
            ForEach(directTodos) { todo in
                todoRow(todo, depth: depth)
            }
        }
    }

    @ViewBuilder
    private func inlineSectionLabel(_ title: String, depth: Int) -> some View {
        Text(title)
            .font(Theme.microFont.weight(.semibold))
            .foregroundStyle(.tertiary)
            .padding(.leading, CGFloat(depth) * 24 + 13)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 12))
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 22))
                .foregroundStyle(.tertiary)
            Text(isAreaMode ? "用右上角按钮新建项目或任务" : "用右上角按钮新建子项目或任务")
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private func projectOutline(_ project: Project, depth: Int) -> some View {
        projectRow(project, depth: depth)

        if !collapsedProjectIDs.contains(project.id) {
            let children = childProjects(of: project)
            ForEach(children) { child in
                AnyView(projectOutline(child, depth: depth + 1))
            }
            let todos = projectTodos(of: project)
            if !todos.isEmpty {
                if !children.isEmpty {
                    inlineSectionLabel("直接任务", depth: depth + 1)
                }
                ForEach(todos) { todo in
                    todoRow(todo, depth: depth + 1)
                }
            }
        }
    }

    private func projectRow(_ project: Project, depth: Int) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                withAnimation(outlineAnimation) {
                    toggleCollapsed(project)
                }
            } label: {
                Image(systemName: collapsedProjectIDs.contains(project.id) ? "chevron.right" : "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 14, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ProgressRing(
                progress: project.progress,
                lineWidth: 2,
                tint: Color(hex: project.colorHex),
                size: 16
            )
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(project.title)
                    .font(Theme.bodyFont.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(projectSubtitle(project))
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                appState.selection = .project(project.id)
            } label: {
                Image(systemName: "chevron.right")
                    .font(Theme.microFont)
                    .foregroundStyle(.tertiary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .padding(.leading, CGFloat(depth) * 16)
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(dropTargetProjectID == project.id ? theme.accent.opacity(0.12) : Color.clear)
        )
        .animation(outlineAnimation, value: dropTargetProjectID)
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let payload = DragPayload(rawValue: raw) else { return false }
            switch payload {
            case .todo(let draggedID):
                guard let todo = allTodos.first(where: { $0.id == draggedID }) else { return false }
                guard todo.project?.id != project.id else { return false }
                TodoOrganizer.move(todo, to: project, in: context)
                return true
            case .project(let draggedID):
                return adoptProject(draggedID, under: project)
            }
        } isTargeted: { targeted in
            withAnimation(outlineAnimation) {
                if targeted {
                    dropTargetProjectID = project.id
                } else if dropTargetProjectID == project.id {
                    dropTargetProjectID = nil
                }
            }
        }
        .contextMenu {
            Button("新建子项目") {
                newProjectContext = NewProjectContext(parent: project)
            }
            Button("新建任务") {
                appState.selection = .project(project.id)
                appState.showingQuickEntry = true
            }
        }
    }

    private func todoRow(_ todo: Todo, depth: Int) -> some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
                .padding(.leading, CGFloat(depth) * 24 + 4)
            TodoRow(todo: todo, showsProject: false, onToggle: { toggle(todo) })
                .padding(.leading, 8)
        }
        .tag(todo.id)
        .contextMenu { contextMenu(for: todo) }
    }

    @ViewBuilder
    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(Theme.microFont.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(nil)
    }

    // MARK: - 卡片模式

    private var cardMode: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 180, maximum: 300), spacing: 14)],
                alignment: .leading,
                spacing: 14
            ) {
                ForEach(rootProjects) { project in
                    ProjectCard(project: project) {
                        appState.selection = .project(project.id)
                    }
                }

                if !directTodos.isEmpty {
                    DirectTasksCard(count: directTodos.count, preview: Array(directTodos.prefix(3)))
                }

                NewProjectCard {
                    newProjectContext = NewProjectContext(parent: nil)
                }
            }
            .padding(18)
        }
    }

    private func createProject(named name: String, parent: Project?) {
        let siblings: [Project]
        if let parent {
            siblings = parent.children
        } else {
            siblings = rootProjects
        }

        let project = Project(
            title: name,
            colorHex: parent?.colorHex ?? self.project?.colorHex ?? "#2D7AF9",
            area: area ?? self.project?.area,
            sortOrder: (siblings.map(\.sortOrder).max() ?? 0) + 1
        )
        project.parent = parent ?? self.project
        context.insert(project)
        try? context.save()
        appState.selection = .project(project.id)
    }

    // MARK: - 数据

    private var directTodos: [Todo] {
        if let area {
            return allTodos
                .filter { $0.project == nil && $0.area?.id == area.id && !appState.hidesCompleted($0) }
                .sorted(by: todoOrder)
        }
        if let project {
            return project.todos
                .filter { !appState.hidesCompleted($0) }
                .sorted(by: todoOrder)
        }
        return []
    }

    private var rootProjects: [Project] {
        if let area {
            return projects
                .filter { $0.area?.id == area.id && $0.parent == nil && !$0.isArchived }
                .sorted { $0.sortOrder < $1.sortOrder }
        }
        if let project {
            return childProjects(of: project)
        }
        return []
    }

    private func childProjects(of project: Project) -> [Project] {
        project.children
            .filter { !$0.isArchived }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func projectTodos(of project: Project) -> [Todo] {
        project.todos
            .filter { !appState.hidesCompleted($0) }
            .sorted(by: todoOrder)
    }

    private var hiddenCompletedCount: Int {
        guard appState.hideCompletedEnabled else { return 0 }
        return allTodos.filter { todo in
            todo.isHiddenCompleted(days: appState.hideCompletedDays) && isInScope(todo)
        }.count
    }

    private func isInScope(_ todo: Todo) -> Bool {
        if let area {
            return todo.area?.id == area.id || todo.project?.area?.id == area.id
        }
        if let project {
            var node = todo.project
            while let current = node {
                if current.id == project.id { return true }
                node = current.parent
            }
        }
        return false
    }

    private func todoOrder(_ lhs: Todo, _ rhs: Todo) -> Bool {
        if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        return lhs.createdDate < rhs.createdDate
    }

    private func projectSubtitle(_ project: Project) -> String {
        let open = project.openTodos.count
        let base = open == 0 ? "没有待办" : "\(open) 项待办"
        let children = project.children.count
        guard children > 0 else { return base }
        return "\(base) · \(children) 个子项目"
    }

    private func toggleCollapsed(_ project: Project) {
        if collapsedProjectIDs.contains(project.id) {
            collapsedProjectIDs.remove(project.id)
        } else {
            collapsedProjectIDs.insert(project.id)
        }
    }

    // MARK: - 操作

    private func toggle(_ todo: Todo) {
        withAnimation(outlineAnimation) {
            if todo.isCompleted {
                CompletionEngine.uncomplete(todo)
            } else {
                CompletionEngine.complete(todo, in: context)
            }
        }
        try? context.save()
    }

    private func adoptProject(_ draggedID: UUID, under parent: Project) -> Bool {
        guard let dragged = projects.first(where: { $0.id == draggedID }) else { return false }
        guard dragged.id != parent.id else { return false }
        guard !isDescendant(parent, of: dragged) else { return false }
        dragged.parent = parent
        dragged.area = parent.area
        try? context.save()
        return true
    }

    private func isDescendant(_ candidate: Project, of ancestor: Project) -> Bool {
        var current = candidate.parent
        while let node = current {
            if node.id == ancestor.id { return true }
            current = node.parent
        }
        return false
    }

    @ViewBuilder
    private func contextMenu(for todo: Todo) -> some View {
        Button(todo.isCompleted ? "标记为未完成" : "完成") {
            toggle(todo)
        }
        Button("移到今天") {
            withAnimation(outlineAnimation) {
                todo.whenDate = Calendar.current.startOfDay(for: .now)
                todo.isSomeday = false
                todo.isDeferred = false
            }
            try? context.save()
        }
        Button("移到某天") {
            withAnimation(outlineAnimation) {
                todo.isSomeday = true
                todo.whenDate = nil
            }
            try? context.save()
        }
        TodoMoveMenu(todo: todo)
        Divider()
        Button("删除", role: .destructive) {
            withAnimation(outlineAnimation) {
                context.delete(todo)
            }
            try? context.save()
        }
    }
}

// MARK: - 卡片

private struct ProjectCard: View {
    var project: Project
    var onOpen: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    private var previewTodos: [Todo] {
        Array(project.openTodos.sorted { $0.sortOrder < $1.sortOrder }.prefix(3))
    }

    private var subtitle: String {
        let open = project.openTodos.count
        let base = open == 0 ? "没有待办" : "\(open) 项待办"
        guard !project.children.isEmpty else { return base }
        return "\(base) · \(project.children.count) 个子项目"
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ProgressRing(
                        progress: project.progress,
                        lineWidth: 2,
                        tint: Color(hex: project.colorHex),
                        size: 18
                    )
                    Text(project.title)
                        .font(Theme.bodyFont.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                Text(subtitle)
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(previewTodos) { todo in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hex: project.colorHex).opacity(0.55))
                                .frame(width: 5, height: 5)
                            Text(todo.title.isEmpty ? "无标题" : todo.title)
                                .font(Theme.microFont)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    if previewTodos.isEmpty {
                        Text("暂无待办")
                            .font(Theme.microFont)
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 148, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                    .fill(theme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                    .strokeBorder(
                        isHovering ? Color(hex: project.colorHex).opacity(0.5) : Color.primary.opacity(0.08),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: .black.opacity(isHovering ? 0.14 : 0.06),
                radius: isHovering ? 10 : 4,
                y: isHovering ? 5 : 2
            )
            .scaleEffect(isHovering && !reduceMotion ? 1.015 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isHovering)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { isHovering = $0 }
        #endif
    }
}

private struct DirectTasksCard: View {
    var count: Int
    var preview: [Todo]

    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "tray")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("直接任务")
                    .font(Theme.bodyFont.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Text("\(count) 项未归类到项目的任务")
                .font(Theme.microFont)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(preview) { todo in
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.secondary.opacity(0.4))
                            .frame(width: 5, height: 5)
                        Text(todo.title.isEmpty ? "无标题" : todo.title)
                            .font(Theme.microFont)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 148, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                .fill(theme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
    }
}

private struct NewProjectCard: View {
    var action: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                Text("新建项目")
                    .font(Theme.captionFont)
            }
            .foregroundStyle(isHovering ? theme.accent : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 148)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                    .fill(Color.primary.opacity(isHovering ? 0.05 : 0.02))
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius + 2)
                    .strokeBorder(
                        isHovering ? theme.accent.opacity(0.6) : Color.primary.opacity(0.15),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isHovering)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { isHovering = $0 }
        #endif
    }
}
