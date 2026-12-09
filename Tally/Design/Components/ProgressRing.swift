import SwiftUI

struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 2
    var tint: Color? = nil
    var size: CGFloat = 16

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var resolvedTint: Color {
        tint ?? theme.accent
    }

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    private var isComplete: Bool {
        clamped >= 1.0
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(resolvedTint.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(resolvedTint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if isComplete {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(resolvedTint)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: clamped)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: isComplete)
        .accessibilityLabel("进度 \(Int(clamped * 100))%")
    }
}
