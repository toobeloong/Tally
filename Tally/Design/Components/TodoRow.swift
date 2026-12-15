import SwiftUI

struct TodoRow: View {
    var todo: Todo
    var showsProject: Bool = true
    var searchQuery: String = ""
    var onToggle: () -> Void

    @State private var isHovering = false
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(iOS)
    @Environment(\.editMode) private var editMode
    #endif

    private var displayTitle: String {
        todo.title.isEmpty ? "无标题" : todo.title
    }

    private var hasMetadata: Bool {
        todo.deadline != nil
            || todo.whenDate != nil
            || (showsProject && todo.project != nil)
            || !todo.tags.isEmpty
            || !todo.checklist.isEmpty
            || todo.repeatRule != nil
            || todo.notes.isEmpty == false
    }

    var body: some View {
        #if os(iOS)
        if editMode?.wrappedValue.isEditing == true {
            rowContent
        } else {
            rowContent.draggable(DragPayload.todo(todo.id).rawValue)
        }
        #else
        rowContent
        #endif
    }

    private var rowContent: some View {
        HStack(alignment: .top, spacing: 10) {
            #if os(macOS)
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
                .frame(width: 8)
                .opacity(isHovering ? 1 : 0)
                .padding(.top, 5)
                .draggable(DragPayload.todo(todo.id).rawValue)
            #endif

            CircleCheckbox(isChecked: todo.isCompleted, action: onToggle)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    HighlightedText(
                        text: displayTitle,
                        query: searchQuery,
                        font: Theme.bodyFont,
                        strikethrough: todo.isCompleted
                    )
                    .foregroundStyle(todo.isCompleted ? Color.secondary : Color.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: todo.isCompleted)

                    if todo.notes.isEmpty == false {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }

                if hasMetadata {
                    metadataLine
                }
            }

            Spacer(minLength: 4)

            trailingIndicators
        }
        .padding(.vertical, theme.rowVerticalPadding)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: theme.cornerRadius)
                .fill(isHovering ? theme.rowHoverBackground : Color.clear)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: isHovering)
        )
        .contentShape(Rectangle())
        #if os(macOS)
        .onHover { isHovering = $0 }
        #endif
    }

    @ViewBuilder
    private var metadataLine: some View {
        HStack(spacing: 6) {
            if let deadline = todo.deadline {
                Label(Self.shortDate(deadline), systemImage: "flag.fill")
                    .labelStyle(.titleAndIcon)
                    .font(Theme.microFont)
                    .foregroundStyle(isOverdue(deadline) ? Color.red : Color.secondary)
            } else if let when = todo.whenDate {
                Label(Self.shortDate(when), systemImage: "calendar")
                    .labelStyle(.titleAndIcon)
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
            }

            if showsProject, let project = todo.project {
                HStack(spacing: 3) {
                    Circle()
                        .fill(Color(hex: project.colorHex))
                        .frame(width: 6, height: 6)
                    Text(project.title)
                        .font(Theme.microFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if todo.repeatRule != nil {
                Image(systemName: "repeat")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            ForEach(todo.tags.prefix(3)) { tag in
                TagChip(title: tag.title, color: Color(hex: tag.colorHex), compact: true)
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private var trailingIndicators: some View {
        let active = todo.activeChecklist
        if !active.isEmpty {
            HStack(spacing: 3) {
                ProgressRing(
                    progress: todo.checklistProgress,
                    lineWidth: 1.5,
                    tint: .secondary,
                    size: 12
                )
                Text("\(active.filter(\.isDone).count)/\(active.count)")
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(active.filter(\.isDone).count)))
                    .animation(reduceMotion ? nil : .snappy, value: active.filter(\.isDone).count)
            }
        }
    }

    private func isOverdue(_ date: Date) -> Bool {
        todo.isOpen && date < Calendar.current.startOfDay(for: .now)
    }

    static func shortDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInTomorrow(date) { return "明天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}
