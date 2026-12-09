import SwiftUI

struct TagChip: View {
    var title: String
    var color: Color
    var compact: Bool = false

    var body: some View {
        Text(title)
            .font(compact ? Theme.microFont : Theme.captionFont)
            .foregroundStyle(color)
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 1 : 2)
            .background(
                Capsule().fill(color.opacity(0.14))
            )
            .lineLimit(1)
    }
}
