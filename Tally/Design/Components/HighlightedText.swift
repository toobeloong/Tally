import SwiftUI

/// 把查询词在文本中高亮显示，用于搜索结果。
struct HighlightedText: View {
    var text: String
    var query: String
    var font: Font = Theme.bodyFont
    var strikethrough: Bool = false

    var body: some View {
        Text(attributed)
            .font(font)
            .strikethrough(strikethrough, color: .secondary)
    }

    private var attributed: AttributedString {
        var result = AttributedString(text)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return result }

        if let range = result.range(of: trimmed, options: .caseInsensitive) {
            result[range].backgroundColor = Color.yellow.opacity(0.35)
            result[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return result
    }
}
