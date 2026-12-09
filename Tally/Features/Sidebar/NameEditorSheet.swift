import SwiftUI

struct NameEditorSheet: View {
    var title: String
    var placeholder: String
    var initialValue: String
    var onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text: String
    @State private var hasAppeared = false
    @State private var pressingCancel = false
    @State private var pressingSave = false
    @FocusState private var focused: Bool

    init(title: String, placeholder: String, initialValue: String = "", onCommit: @escaping (String) -> Void) {
        self.title = title
        self.placeholder = placeholder
        self.initialValue = initialValue
        self.onCommit = onCommit
        _text = State(initialValue: initialValue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(Theme.contentTitleFont)

            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(commit)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .scaleEffect(pressingCancel && !reduceMotion ? 0.95 : 1.0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressingCancel)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in pressingCancel = true }
                            .onEnded { _ in pressingCancel = false }
                    )
                Button("保存") { commit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty)
                    .scaleEffect(pressingSave && !reduceMotion ? 0.95 : 1.0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressingSave)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in pressingSave = true }
                            .onEnded { _ in pressingSave = false }
                    )
            }
        }
        .padding(20)
        .frame(minWidth: 340)
        .opacity(hasAppeared || reduceMotion ? 1 : 0)
        .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.97, anchor: .center)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: hasAppeared)
        .onAppear {
            focused = true
            if !hasAppeared { hasAppeared = true }
        }
    }

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func commit() {
        guard !trimmed.isEmpty else { return }
        onCommit(trimmed)
        dismiss()
    }
}
