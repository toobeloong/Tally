import SwiftUI

struct CircleCheckbox: View {
    var isChecked: Bool
    var tint: Color? = nil
    var size: CGFloat = 20
    var action: () -> Void

    @State private var isHovering = false
    @State private var isPressing = false
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var resolvedTint: Color {
        tint ?? theme.accent
    }

    private var ringSpring: Animation? {
        reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7)
    }

    private var popSpring: Animation? {
        reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.55)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isChecked ? resolvedTint : Color.clear)
                Circle()
                    .strokeBorder(
                        isChecked ? resolvedTint : Color.secondary.opacity(isHovering ? 0.7 : 0.35),
                        lineWidth: 1.5
                    )
                if isChecked {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: size, height: size)
            .scaleEffect(isChecked && !reduceMotion ? 1.0 : (isPressing ? 0.9 : 1.0))
            .contentShape(Rectangle())
            .animation(ringSpring, value: isHovering)
            .animation(popSpring, value: isChecked)
            .animation(ringSpring, value: isPressing)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressing = true }
                .onEnded { _ in isPressing = false }
        )
        .accessibilityLabel(isChecked ? "标记为未完成" : "标记为完成")
    }
}
