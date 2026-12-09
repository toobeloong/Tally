import Foundation

enum TodoFingerprint {
    static func make(
        title: String,
        notes: String,
        projectTitle: String?,
        areaTitle: String?,
        statusRaw: Int
    ) -> String {
        [
            title,
            notes,
            projectTitle ?? "",
            areaTitle ?? "",
            String(statusRaw)
        ].joined(separator: "\u{1F}")
    }

    static func make(for todo: Todo) -> String? {
        guard todo.repeatRule == nil else { return nil }
        return make(
            title: todo.title,
            notes: todo.notes,
            projectTitle: todo.project?.title,
            areaTitle: todo.area?.title,
            statusRaw: todo.statusRaw
        )
    }
}
