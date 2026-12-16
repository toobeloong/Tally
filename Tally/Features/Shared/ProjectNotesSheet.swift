import SwiftUI
import SwiftData

struct ProjectNotesSheet: View {
    @Bindable var project: Project

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.appTheme) private var theme

    var body: some View {
        NavigationStack {
            TextEditor(text: $project.notes)
                .font(Theme.captionFont)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: theme.cornerRadius)
                        .fill(theme.cardBackground)
                )
                .padding(16)
                .background(theme.windowBackground.ignoresSafeArea())
                .navigationTitle("项目备注")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            try? context.save()
                            dismiss()
                        }
                    }
                }
        }
        .frame(minWidth: 340, minHeight: 300)
    }
}
