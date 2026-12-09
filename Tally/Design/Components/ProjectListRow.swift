import SwiftUI

struct ProjectListRow: View {
    var project: Project
    var onOpen: () -> Void

    private var subtitle: String {
        let open = project.openTodos.count
        let base = open == 0 ? "没有待办" : "\(open) 项待办"
        guard !project.children.isEmpty else { return base }
        return "\(base) · \(project.children.count) 个子项目"
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                ProgressRing(
                    progress: project.progress,
                    lineWidth: 2,
                    tint: Color(hex: project.colorHex),
                    size: 16
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(project.title)
                        .font(Theme.bodyFont)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(Theme.microFont)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(Theme.microFont)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
