import SwiftUI
import SwiftData

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var todos: [Todo]
    @Query(sort: \Area.sortOrder) private var areas: [Area]
    @Query(sort: \Project.sortOrder) private var projects: [Project]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    @State private var creatingKind: CreationKind?
    @State private var newProjectTarget: NewProjectTarget?
    @State private var renameTarget: RenameTarget?
    @State private var notesTarget: Project?
    @State private var dropTargetID: UUID?

    private var sidebarAnimation: Animation {
        reduceMotion ? .default : .spring(response: 0.3, dampingFraction: 0.8)
    }

    private struct NewProjectTarget: Identifiable {
        let id = UUID()
        var area: Area?
        var parent: Project?
    }

    private struct RenameTarget: Identifiable {
        let id = UUID()
        var currentName: String
        var title: String
        var placeholder: String
        var onCommit: (String) -> Void
    }

    enum CreationKind: String, Identifiable {
        case project
        case area
        case tag

        var id: String { rawValue }

        var title: String {
            switch self {
            case .project: "新建项目"
            case .area: "新建区域"
            case .tag: "新建标签"
            }
        }

        var placeholder: String {
            switch self {
            case .project: "项目名称"
            case .area: "区域名称"
            case .tag: "标签名称"
            }
        }
    }

    var body: some View {
        @Bindable var state = appState

        List(selection: $state.selection) {
            Section {
                ForEach(WhenBucket.allCases) { bucket in
                    Label(bucket.title, systemImage: bucket.systemImage)
                        .badge(bucketCount(bucket))
                        .tag(SidebarSelection.bucket(bucket))
                }
            }

            ForEach(areas) { area in
                Section(area.title) {
                    Label("全部", systemImage: "square.stack.3d.down.right")
                        .badge(area.allOpenTodos.count)
                        .contentShape(Rectangle())
                        .background(dropTargetID == area.id ? theme.accent.opacity(0.12) : Color.clear)
                        .animation(sidebarAnimation, value: dropTargetID)
                        .dropDestination(for: String.self) { items, _ in
                            guard let raw = items.first, let payload = DragPayload(rawValue: raw) else { return false }
                            switch payload {
                            case .project(let draggedID):
                                return assignProject(draggedID, toArea: area)
                            case .todo(let draggedID):
                                return assignTodo(draggedID, toArea: area)
                            }
                        } isTargeted: { targeted in
                            withAnimation(sidebarAnimation) {
                                if targeted {
                                    dropTargetID = area.id
                                } else if dropTargetID == area.id {
                                    dropTargetID = nil
                                }
                            }
                        }
                        .tag(SidebarSelection.area(area.id))
                        .contextMenu {
                            Button("新建项目") {
                                newProjectTarget = NewProjectTarget(area: area, parent: nil)
                            }
                            Button("新建任务") {
                                appState.selection = .area(area.id)
                                appState.showingQuickEntry = true
                            }
                            Button("重命名区域") {
                                renameTarget = RenameTarget(
                                    currentName: area.title,
                                    title: "重命名区域",
                                    placeholder: "区域名称",
                                    onCommit: { newTitle in
                                        area.title = newTitle
                                        try? context.save()
                                    }
                                )
                            }
                            Divider()
                            Button("删除区域", role: .destructive) {
                                context.delete(area)
                                try? context.save()
                            }
                        }

                    ForEach(rootProjects(in: area)) { project in
                        projectTreeRow(project, depth: 1)
                    }
                }
            }

            let looseProjects = projects.filter { $0.area == nil && $0.parent == nil && !$0.isArchived }
            if !looseProjects.isEmpty {
                Section("项目") {
                    ForEach(looseProjects) { project in
                        projectTreeRow(project, depth: 0)
                    }
                }
            }

            if !tags.isEmpty {
                Section("标签") {
                    ForEach(tags) { tag in
                        HStack(spacing: 7) {
                            Circle()
                                .fill(Color(hex: tag.colorHex))
                                .frame(width: 7, height: 7)
                            Text(tag.title)
                        }
                        .badge(tag.openTodos.count)
                        .tag(SidebarSelection.tag(tag.id))
                        .contextMenu {
                            Button("重命名标签") {
                                renameTarget = RenameTarget(
                                    currentName: tag.title,
                                    title: "重命名标签",
                                    placeholder: "标签名称",
                                    onCommit: { newTitle in
                                        tag.title = newTitle
                                        try? context.save()
                                    }
                                )
                            }
                            Divider()
                            Button("删除标签", role: .destructive) {
                                context.delete(tag)
                                try? context.save()
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .animation(sidebarAnimation, value: appState.selection)
        .navigationTitle("Tally")
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 6) {
                Menu {
                    Button("新建项目") { creatingKind = .project }
                    Button("新建区域") { creatingKind = .area }
                    Button("新建标签") { creatingKind = .tag }
                } label: {
                    Label("新建", systemImage: "plus")
                        .font(Theme.captionFont)
                }
                #if os(macOS)
                .menuStyle(.borderlessButton)
                #endif
                .fixedSize()

                Spacer()

                Button {
                    appState.showingSettings = true
                } label: {
                    Label("设置", systemImage: "gearshape")
                        .font(Theme.captionFont)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.bar)
        }
        .sheet(item: $creatingKind) { kind in
            NameEditorSheet(title: kind.title, placeholder: kind.placeholder) { name in
                create(kind, name: name)
            }
        }
        .sheet(item: $newProjectTarget) { target in
            NameEditorSheet(
                title: target.parent == nil ? "新建项目" : "新建子项目",
                placeholder: target.parent == nil ? "项目名称" : "子项目名称"
            ) { name in
                createProject(name: name, area: target.area, parent: target.parent)
            }
        }
        .sheet(item: $renameTarget) { target in
            NameEditorSheet(
                title: target.title,
                placeholder: target.placeholder,
                initialValue: target.currentName
            ) { name in
                target.onCommit(name)
            }
        }
        .sheet(item: $notesTarget) { project in
            ProjectNotesSheet(project: project)
        }
    }

    private func bucketCount(_ bucket: WhenBucket) -> Int {
        todos.filter { todo in
            guard todo.bucket() == bucket else { return false }
            return !appState.hidesCompleted(todo)
        }.count
    }

    @ViewBuilder
    private func projectTreeRow(_ project: Project, depth: Int) -> some View {
        ProjectSidebarRow(project: project)
            .padding(.leading, CGFloat(depth) * 12)
            .contentShape(Rectangle())
            .background(dropTargetID == project.id ? theme.accent.opacity(0.12) : Color.clear)
            .animation(sidebarAnimation, value: dropTargetID)
            .draggable(DragPayload.project(project.id).rawValue)
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first, let payload = DragPayload(rawValue: raw) else { return false }
                switch payload {
                case .project(let draggedID):
                    return assignProject(draggedID, toParent: project)
                case .todo(let draggedID):
                    return assignTodo(draggedID, to: project)
                }
            } isTargeted: { targeted in
                withAnimation(sidebarAnimation) {
                    if targeted {
                        dropTargetID = project.id
                    } else if dropTargetID == project.id {
                        dropTargetID = nil
                    }
                }
            }
            .tag(SidebarSelection.project(project.id))
            .contextMenu {
                Button("新建子项目") {
                    newProjectTarget = NewProjectTarget(area: project.area, parent: project)
                }
                Button("新建任务") {
                    appState.selection = .project(project.id)
                    appState.showingQuickEntry = true
                }
                Button("重命名项目") {
                    renameTarget = RenameTarget(
                        currentName: project.title,
                        title: "重命名项目",
                        placeholder: "项目名称",
                        onCommit: { newTitle in
                            project.title = newTitle
                            try? context.save()
                        }
                    )
                }
                Button("项目备注…") {
                    notesTarget = project
                }
                Divider()
                Button(project.children.isEmpty ? "删除项目" : "删除项目及其子项目", role: .destructive) {
                    context.delete(project)
                    try? context.save()
                }
            }

        ForEach(sortedChildren(of: project)) { child in
            AnyView(projectTreeRow(child, depth: depth + 1))
        }
        .animation(sidebarAnimation, value: sortedChildren(of: project).map(\.id))
    }

    private func rootProjects(in area: Area) -> [Project] {
        projects
            .filter { $0.area?.id == area.id && $0.parent == nil && !$0.isArchived }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func sortedChildren(of project: Project) -> [Project] {
        project.children
            .filter { !$0.isArchived }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func create(_ kind: CreationKind, name: String) {
        switch kind {
        case .project:
            let project = Project(title: name, sortOrder: nextProjectOrder)
            context.insert(project)
            appState.selection = .project(project.id)
        case .area:
            let area = Area(title: name, sortOrder: nextAreaOrder)
            context.insert(area)
            appState.selection = .area(area.id)
        case .tag:
            let tag = Tag(title: name, sortOrder: nextTagOrder)
            context.insert(tag)
            appState.selection = .tag(tag.id)
        }
        try? context.save()
    }

    private func createProject(name: String, area: Area?, parent: Project?) {
        let siblings: [Project]
        if let parent {
            siblings = parent.children
        } else {
            siblings = projects.filter { $0.area?.id == area?.id && $0.parent == nil }
        }

        let project = Project(
            title: name,
            colorHex: parent?.colorHex ?? "#2D7AF9",
            area: parent?.area ?? area,
            sortOrder: (siblings.map(\.sortOrder).max() ?? 0) + 1
        )
        project.parent = parent
        context.insert(project)
        try? context.save()
        appState.selection = .project(project.id)
    }

    private func assignProject(_ draggedID: UUID, toArea area: Area) -> Bool {
        guard let dragged = projects.first(where: { $0.id == draggedID }) else { return false }
        guard dragged.area?.id != area.id || dragged.parent != nil else { return false }
        dragged.area = area
        dragged.parent = nil
        try? context.save()
        return true
    }

    private func assignProject(_ draggedID: UUID, toParent parent: Project) -> Bool {
        guard let dragged = projects.first(where: { $0.id == draggedID }) else { return false }
        guard dragged.id != parent.id else { return false }
        guard !isDescendant(parent, of: dragged) else { return false }
        dragged.parent = parent
        dragged.area = parent.area
        try? context.save()
        return true
    }

    private func assignTodo(_ draggedID: UUID, to project: Project) -> Bool {
        guard let todo = todos.first(where: { $0.id == draggedID }) else { return false }
        guard todo.project?.id != project.id else { return false }
        TodoOrganizer.move(todo, to: project, in: context)
        return true
    }

    private func assignTodo(_ draggedID: UUID, toArea area: Area) -> Bool {
        guard let todo = todos.first(where: { $0.id == draggedID }) else { return false }
        guard todo.project != nil || todo.area?.id != area.id else { return false }
        TodoOrganizer.move(todo, to: area, in: context)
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

    private var nextProjectOrder: Double {
        (projects.map(\.sortOrder).max() ?? 0) + 1
    }

    private var nextAreaOrder: Double {
        (areas.map(\.sortOrder).max() ?? 0) + 1
    }

    private var nextTagOrder: Double {
        (tags.map(\.sortOrder).max() ?? 0) + 1
    }
}

struct ProjectSidebarRow: View {
    var project: Project

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 7) {
            ProgressRing(progress: project.progress, lineWidth: 1.8, tint: Color(hex: project.colorHex), size: 12)
            Text(project.title)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("\(project.openTodos.count)")
                .font(Theme.microFont)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(project.openTodos.count)))
                .animation(reduceMotion ? nil : .snappy, value: project.openTodos.count)
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovering ? theme.rowHoverBackground : Color.clear)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: isHovering)
        )
        #if os(macOS)
        .onHover { isHovering = $0 }
        #endif
    }
}
