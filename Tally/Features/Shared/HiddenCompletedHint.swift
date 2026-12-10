import SwiftUI

struct HiddenCompletedHint: View {
    var hiddenCount: Int
    var onToggle: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if hiddenCount > 0 {
            HStack(spacing: 6) {
                Image(systemName: "clock.badge.checkmark")
                Text(appState.showAllCompleted ? "已显示全部完成的任务" : "已自动隐藏 \(hiddenCount) 条较早完成的任务")
                Spacer(minLength: 8)
                Button(appState.showAllCompleted ? "恢复隐藏" : "显示全部", action: onToggle)
                    .buttonStyle(.plain)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.accent)
            }
            .font(Theme.microFont)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.bar)
            .transition(reduceMotion ? .identity : .opacity)
        }
    }
}
