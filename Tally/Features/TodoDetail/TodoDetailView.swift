import SwiftUI
import SwiftData

struct TodoDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme
    @Query private var allTodos: [Todo]

    private var todo: Todo? {
        guard let id = appState.selectedTodoID else { return nil }
        return allTodos.first { $0.id == id }
    }

    var body: some View {
        Group {
            if let todo {
                TodoEditorView(todo: todo)
            } else {
                ContentUnavailableView(
                    "选择一个任务",
                    systemImage: "checklist",
                    description: Text("从中间列表选择任务查看详情，或按 ⌘N 新建。")
                )
                    .background(Color.clear)
            }
        }
    }
}

struct TodoDetailDestination: View {
    let todoID: UUID
    @Query private var allTodos: [Todo]

    var body: some View {
        if let todo = allTodos.first(where: { $0.id == todoID }) {
            TodoEditorView(todo: todo)
        } else {
            ContentUnavailableView("任务不存在", systemImage: "questionmark.folder")
        }
    }
}

struct TodoEditorView: View {
    @Bindable var todo: Todo
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Project.sortOrder) private var projects: [Project]
    @Query(sort: \Area.sortOrder) private var areas: [Area]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    @State private var newChecklistTitle: String = ""
    @State private var showCancelledChecklist: Bool = false
    @State private var showingProjectPicker: Bool = false
    @State private var showingAreaPicker: Bool = false
    @FocusState private var titleFocused: Bool
    @State private var hasAppeared: Bool = false

    private var detailAnimation: Animation {
        reduceMotion ? .default : .spring(response: 0.3, dampingFraction: 0.8)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                titleSection
                statusToggle
                datesSection
                ReminderSection(todo: todo)
                organizationSection
                checklistSection
                notesSection
                repeatSection
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(hasAppeared || reduceMotion ? 1 : 0)
            .offset(y: hasAppeared || reduceMotion ? 0 : 6)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: hasAppeared)
        }
        .navigationTitle(todo.title.isEmpty ? "任务详情" : todo.title)
        .onAppear {
            if todo.area == nil, let inherited = todo.project?.area {
                todo.area = inherited
                try? context.save()
            }
            if !hasAppeared {
                hasAppeared = true
            }
        }
        .onChange(of: todo.title) { _, _ in
            todo.modifiedDate = .now
        }
    }

    // MARK: - 标题

    private var titleSection: some View {
        HStack(alignment: .top, spacing: 10) {
            CircleCheckbox(isChecked: todo.isCompleted, size: 22) {
                if todo.isCompleted {
                    todo.status = .open
                    todo.completedDate = nil
                } else {
                    CompletionEngine.complete(todo, in: context)
                }
                try? context.save()
            }
            .padding(.top, 3)

            TextField("任务标题", text: $todo.title, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 24, weight: .bold))
                .focused($titleFocused)
                .onSubmit { try? context.save() }
        }
    }

    private var statusToggle: some View {
        HStack(spacing: 8) {
            ForEach(TodoStatus.allCases) { status in
                Button {
                    withAnimation(detailAnimation) {
                        todo.status = status
                        if status == .completed {
                            todo.completedDate = .now
                        } else {
                            todo.completedDate = nil
                        }
                    }
                    try? context.save()
                } label: {
                    Text(status.title)
                        .font(Theme.captionFont)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(todo.status == status ? theme.accent.opacity(0.16) : Color.secondary.opacity(0.1))
                        )
                        .foregroundStyle(todo.status == status ? theme.accent : Color.secondary)
                        .scaleEffect(todo.status == status && !reduceMotion ? 1.03 : 1.0)
                        .animation(detailAnimation, value: todo.status)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 日期

    private var datesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("时间")

            HStack(spacing: 24) {
                DateRow(title: "计划日", date: $todo.whenDate)
                DateRow(title: "截止日", date: $todo.deadline)
            }

            HStack(spacing: 16) {
                Toggle("某天", isOn: $todo.isSomeday)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                Toggle("已延迟", isOn: $todo.isDeferred)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
            }
            .font(Theme.captionFont)
        }
        .onChange(of: todo.whenDate) { _, _ in save() }
        .onChange(of: todo.deadline) { _, _ in save() }
        .onChange(of: todo.isSomeday) { _, _ in save() }
        .onChange(of: todo.isDeferred) { _, _ in save() }
    }

    // MARK: - 归类

    private var organizationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("归类")

            organizationRow(title: "项目", value: todo.project.map(projectPathLabel) ?? "无") {
                showingProjectPicker = true
            }
            .popover(isPresented: $showingProjectPicker) {
                EntityPicker(
                    title: "选择项目",
                    noneLabel: "无项目",
                    items: projects.filter { !$0.isArchived },
                    label: projectPathLabel,
                    selectedID: todo.project?.id
                ) { project in
                    todo.project = project
                }
            }

            organizationRow(title: "区域", value: todo.area?.title ?? "无") {
                showingAreaPicker = true
            }
            .popover(isPresented: $showingAreaPicker) {
                EntityPicker(
                    title: "选择区域",
                    noneLabel: "无区域",
                    items: areas,
                    label: { $0.title },
                    selectedID: todo.area?.id
                ) { area in
                    todo.area = area
                }
            }
        }
        .onChange(of: todo.project) { _, newProject in
            if todo.area == nil, let inherited = newProject?.area {
                todo.area = inherited
            }
            save()
        }
        .onChange(of: todo.area) { _, _ in save() }
    }

    private func organizationRow(title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(value)
                    .font(Theme.captionFont)
                    .foregroundStyle(value == "无" ? Color.secondary : Color.primary)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func projectPathLabel(_ project: Project) -> String {
        var components = [project.title]
        var parent = project.parent
        while let node = parent {
            components.insert(node.title, at: 0)
            parent = node.parent
        }
        if let area = project.area {
            components.insert(area.title, at: 0)
        }
        return components.joined(separator: " / ")
    }

    // MARK: - 清单

    private var checklistSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel("清单")
                Spacer()
                if !todo.activeChecklist.isEmpty {
                    Text("\(todo.activeChecklist.filter(\.isDone).count)/\(todo.activeChecklist.count)")
                        .font(Theme.microFont)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(todo.activeChecklist.filter(\.isDone).count)))
                        .animation(reduceMotion ? nil : .snappy, value: todo.activeChecklist.filter(\.isDone).count)
                }
            }

            ForEach(todo.activeChecklist.sorted(by: { $0.sortOrder < $1.sortOrder })) { item in
                HStack(spacing: 8) {
                    Button {
                        withAnimation(detailAnimation) {
                            item.isDone.toggle()
                        }
                        save()
                    } label: {
                        Image(systemName: item.isDone ? "checkmark.square.fill" : "square")
                            .foregroundStyle(item.isDone ? theme.accent : Color.secondary)
                            .scaleEffect(item.isDone && !reduceMotion ? 1.1 : 1.0)
                            .animation(detailAnimation, value: item.isDone)
                    }
                    .buttonStyle(.plain)

                    TextField("清单项", text: Binding(
                        get: { item.title },
                        set: { item.title = $0; save() }
                    ))
                    .textFieldStyle(.plain)
                    .font(Theme.captionFont)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? Color.secondary : Color.primary)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: item.isDone)

                    Button {
                        withAnimation(detailAnimation) {
                            item.cancelledDate = .now
                        }
                        save()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("取消清单项（保留记录）")
                }
            }

            cancelledChecklistGroup

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                TextField("添加清单项", text: $newChecklistTitle)
                    .textFieldStyle(.plain)
                    .font(Theme.captionFont)
                    .onSubmit(addChecklistItem)
            }
        }
    }

    @ViewBuilder
    private var cancelledChecklistGroup: some View {
        let cancelled = todo.cancelledChecklist.sorted(by: { $0.sortOrder < $1.sortOrder })
        if !cancelled.isEmpty {
            DisclosureGroup(isExpanded: $showCancelledChecklist) {
                ForEach(cancelled) { item in
                    HStack(spacing: 8) {
                        Image(systemName: "xmark.square")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                        Text(item.title)
                            .font(Theme.captionFont)
                            .strikethrough()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button("恢复") {
                            withAnimation(detailAnimation) {
                                item.cancelledDate = nil
                            }
                            save()
                        }
                        .buttonStyle(.plain)
                        .font(Theme.microFont)
                        .foregroundStyle(theme.accent)
                    }
                    .contextMenu {
                        Button(role: .destructive) {
                            withAnimation(detailAnimation) {
                                todo.checklist.removeAll { $0.id == item.id }
                                context.delete(item)
                            }
                            save()
                        } label: {
                            Label("彻底删除", systemImage: "trash")
                        }
                    }
                }
                .padding(.leading, 14)
            } label: {
                Text("已取消 \(cancelled.count) 项")
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 备注

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("备注")
            TextField("补充说明…", text: $todo.notes, axis: .vertical)
                .textFieldStyle(.plain)
                .font(Theme.captionFont)
                .lineLimit(4...12)
                .onChange(of: todo.notes) { _, _ in save() }
        }
    }

    // MARK: - 重复

    private var repeatSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("重复")

            if let rule = todo.repeatRule {
                HStack(spacing: 8) {
                    Text(rule.summary)
                        .font(Theme.captionFont)
                    Spacer()
                    Button("移除") {
                        todo.repeatRule = nil
                        save()
                    }
                    .font(Theme.microFont)
                }
            } else {
                HStack(spacing: 6) {
                    ForEach(RepeatRule.Unit.allCases) { unit in
                        Button("每\(unit.title)") {
                            todo.repeatRule = RepeatRule(unit: unit, interval: 1, anchor: .scheduledDate)
                            save()
                        }
                        .font(Theme.microFont)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: - 操作

    private func addChecklistItem() {
        let title = newChecklistTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let next = (todo.checklist.map(\.sortOrder).max() ?? 0) + 1
        let item = ChecklistItem(title: title, sortOrder: next, todo: todo)
        context.insert(item)
        todo.checklist.append(item)
        newChecklistTitle = ""
        save()
    }

    private func save() {
        todo.modifiedDate = .now
        try? context.save()
    }
}

struct SectionLabel: View {
    var title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(Theme.microFont.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }
}

struct DateRow: View {
    var title: String
    @Binding var date: Date?

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)

            if let date {
                DatePicker(
                    "",
                    selection: Binding(
                        get: { date },
                        set: { self.date = $0 }
                    ),
                    displayedComponents: [.date]
                )
                .labelsHidden()
                .datePickerStyle(.compact)

                Button {
                    self.date = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            } else {
                Button("设置") {
                    self.date = Calendar.current.startOfDay(for: .now)
                }
                .font(Theme.microFont)
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
    }
}
