import SwiftUI

enum EntitySearch {
    static func filter<T>(
        _ items: [T],
        query: String,
        label: (T) -> String,
        subtitle: ((T) -> String?)? = nil
    ) -> [T] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter { item in
            if label(item).localizedCaseInsensitiveContains(trimmed) { return true }
            if let subtitle, let value = subtitle(item), value.localizedCaseInsensitiveContains(trimmed) { return true }
            return false
        }
    }
}

struct EntityPicker<Item: Identifiable>: View where Item.ID == UUID {
    var title: String
    var noneLabel: String
    var items: [Item]
    var label: (Item) -> String
    var subtitle: ((Item) -> String)? = nil
    var selectedID: UUID? = nil
    var onSelect: (Item?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var theme
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var filteredItems: [Item] {
        EntitySearch.filter(items, query: query, label: label, subtitle: subtitle)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchField
            list
        }
        .frame(minWidth: 260, minHeight: 320)
        .onAppear { searchFocused = true }
    }

    private var header: some View {
        HStack {
            Text(title)
                .font(Theme.captionFont.weight(.semibold))
            Spacer()
            Button("关闭") { dismiss() }
                .font(Theme.microFont)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            TextField("搜索", text: $query)
                .textFieldStyle(.plain)
                .font(Theme.captionFont)
                .focused($searchFocused)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.06))
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private var list: some View {
        List {
            Button {
                onSelect(nil)
                dismiss()
            } label: {
                row(title: noneLabel, isSelected: selectedID == nil)
            }
            .buttonStyle(.plain)

            ForEach(filteredItems) { item in
                Button {
                    onSelect(item)
                    dismiss()
                } label: {
                    row(
                        title: label(item),
                        subtitle: subtitle?(item),
                        isSelected: selectedID == item.id
                    )
                }
                .buttonStyle(.plain)
            }

            if filteredItems.isEmpty {
                Text("没有匹配项")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
    }

    private func row(title: String, subtitle: String? = nil, isSelected: Bool) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.captionFont)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Theme.microFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.accent)
            }
        }
        .contentShape(Rectangle())
    }
}
