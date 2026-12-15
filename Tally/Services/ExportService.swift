import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum ExportFormat: String, CaseIterable, Identifiable {
    case json
    case csv
    case markdown

    var id: String { rawValue }

    var title: String {
        switch self {
        case .json: "JSON 备份"
        case .csv: "CSV 表格"
        case .markdown: "Markdown 文档"
        }
    }

    var fileExtension: String {
        switch self {
        case .json: "json"
        case .csv: "csv"
        case .markdown: "md"
        }
    }

    var contentType: UTType {
        switch self {
        case .json: .json
        case .csv: .commaSeparatedText
        case .markdown: UTType(importedAs: "net.daringfireball.markdown")
        }
    }
}

enum ExportTimeRange: String, CaseIterable, Identifiable {
    case all
    case thisMonth
    case thisYear
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .thisMonth: "本月"
        case .thisYear: "本年"
        case .custom: "自定义"
        }
    }
}

enum ExportDateField: String, CaseIterable, Identifiable {
    case created
    case completed
    case scheduled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .created: "创建时间"
        case .completed: "完成时间"
        case .scheduled: "计划日"
        }
    }
}

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { ExportFormat.allCases.map(\.contentType) }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum ExportService {
    static func filterTodos(
        _ todos: [Todo],
        range: ExportTimeRange,
        field: ExportDateField,
        customStart: Date = .distantPast,
        customEnd: Date = .distantFuture,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [Todo] {
        guard let interval = dateInterval(
            for: range,
            customStart: customStart,
            customEnd: customEnd,
            calendar: calendar,
            now: now
        ) else {
            return todos
        }
        return todos.filter { todo in
            guard let date = date(for: todo, field: field) else { return false }
            return date >= interval.start && date < interval.end
        }
    }

    private static func date(for todo: Todo, field: ExportDateField) -> Date? {
        switch field {
        case .created: todo.createdDate
        case .completed: todo.completedDate
        case .scheduled: todo.whenDate
        }
    }

    private static func dateInterval(
        for range: ExportTimeRange,
        customStart: Date,
        customEnd: Date,
        calendar: Calendar,
        now: Date
    ) -> DateInterval? {
        switch range {
        case .all:
            return nil
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: now)
        case .thisYear:
            return calendar.dateInterval(of: .year, for: now)
        case .custom:
            let start = calendar.startOfDay(for: customStart)
            let endDay = calendar.startOfDay(for: customEnd)
            let end = calendar.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            return DateInterval(start: start, end: max(start, end))
        }
    }

    static func makeData(
        format: ExportFormat,
        areas: [Area],
        projects: [Project],
        tags: [Tag],
        todos: [Todo]
    ) throws -> Data {
        switch format {
        case .json: try makeJSON(areas: areas, projects: projects, tags: tags, todos: todos)
        case .csv: makeCSV(todos: todos)
        case .markdown: makeMarkdown(areas: areas, projects: projects, todos: todos)
        }
    }

    // MARK: - JSON

    private struct JSONArea: Codable {
        var id: UUID
        var title: String
        var notes: String
        var sortOrder: Double
    }

    private struct JSONProject: Codable {
        var id: UUID
        var title: String
        var notes: String
        var colorHex: String
        var sortOrder: Double
        var isArchived: Bool
        var areaID: UUID?
        var parentID: UUID?
    }

    private struct JSONTag: Codable {
        var id: UUID
        var title: String
        var colorHex: String
        var sortOrder: Double
    }

    private struct JSONChecklistItem: Codable {
        var title: String
        var isDone: Bool
        var sortOrder: Double
        var cancelledDate: Date?
    }

    private struct JSONTodo: Codable {
        var id: UUID
        var title: String
        var notes: String
        var status: String
        var createdDate: Date
        var modifiedDate: Date
        var completedDate: Date?
        var whenDate: Date?
        var deadline: Date?
        var isSomeday: Bool
        var isDeferred: Bool
        var sortOrder: Double
        var reminderDate: Date?
        var projectTitle: String?
        var areaTitle: String?
        var projectID: UUID?
        var areaID: UUID?
        var repeatRule: RepeatRule?
        var repeatSeriesID: UUID?
        var checklist: [JSONChecklistItem]
        var tagTitles: [String]
    }

    private struct JSONPayload: Codable {
        var schemaVersion: Int
        var exportedAt: Date
        var areas: [JSONArea]
        var projects: [JSONProject]
        var tags: [JSONTag]
        var todos: [JSONTodo]
    }

    private static func makeJSON(
        areas: [Area],
        projects: [Project],
        tags: [Tag],
        todos: [Todo]
    ) throws -> Data {
        let areaDTOs = areas
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { JSONArea(id: $0.id, title: $0.title, notes: $0.notes, sortOrder: $0.sortOrder) }

        let projectDTOs = projects
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { JSONProject(
                id: $0.id,
                title: $0.title,
                notes: $0.notes,
                colorHex: $0.colorHex,
                sortOrder: $0.sortOrder,
                isArchived: $0.isArchived,
                areaID: $0.area?.id,
                parentID: $0.parent?.id
            ) }

        let tagDTOs = tags
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { JSONTag(id: $0.id, title: $0.title, colorHex: $0.colorHex, sortOrder: $0.sortOrder) }

        let todoDTOs = todos
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { todo -> JSONTodo in
                let checklistDTOs = todo.checklist
                    .sorted { $0.sortOrder < $1.sortOrder }
                    .map { JSONChecklistItem(title: $0.title, isDone: $0.isDone, sortOrder: $0.sortOrder, cancelledDate: $0.cancelledDate) }
                let tagTitles = todo.tags
                    .sorted { $0.sortOrder < $1.sortOrder }
                    .map(\.title)
                return JSONTodo(
                    id: todo.id,
                    title: todo.title,
                    notes: todo.notes,
                    status: todo.status == .completed ? "completed"
                        : (todo.status == .canceled ? "canceled" : "open"),
                    createdDate: todo.createdDate,
                    modifiedDate: todo.modifiedDate,
                    completedDate: todo.completedDate,
                    whenDate: todo.whenDate,
                    deadline: todo.deadline,
                    isSomeday: todo.isSomeday,
                    isDeferred: todo.isDeferred,
                    sortOrder: todo.sortOrder,
                    reminderDate: todo.reminderDate,
                    projectTitle: todo.project?.title,
                    areaTitle: todo.area?.title,
                    projectID: todo.project?.id,
                    areaID: todo.area?.id,
                    repeatRule: todo.repeatRule,
                    repeatSeriesID: todo.repeatSeriesID,
                    checklist: checklistDTOs,
                    tagTitles: tagTitles
                )
            }

        let payload = JSONPayload(
            schemaVersion: 2,
            exportedAt: .now,
            areas: areaDTOs,
            projects: projectDTOs,
            tags: tagDTOs,
            todos: todoDTOs
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    // MARK: - CSV

    private static func makeCSV(todos: [Todo]) -> Data {
        let header = "标题,状态,项目,区域,标签,计划日,截止日,完成日,备注,清单完成数,清单总数"
        let rows = todos.sorted { $0.sortOrder < $1.sortOrder }.map { todo -> String in
            let statusTitle = todo.status.title
            let projectTitle = todo.project?.title ?? ""
            let areaTitle = todo.area?.title ?? ""
            let tagTitles = todo.tags
                .sorted { $0.sortOrder < $1.sortOrder }
                .map(\.title)
                .joined(separator: "; ")
            let when = todo.whenDate.map { csvDate($0) } ?? ""
            let deadline = todo.deadline.map { csvDate($0) } ?? ""
            let completed = todo.completedDate.map { csvDate($0) } ?? ""
            let notes = todo.notes
            let doneCount = todo.activeChecklist.filter(\.isDone).count
            let totalCount = todo.activeChecklist.count

            let fields = [
                todo.title, statusTitle, projectTitle, areaTitle, tagTitles,
                when, deadline, completed, notes,
                String(doneCount), String(totalCount)
            ]
            return fields.map(escapeCSV).joined(separator: ",")
        }

        let bom = Data([0xEF, 0xBB, 0xBF])
        let body = ([header] + rows).joined(separator: "\r\n")
        return bom + Data(body.utf8)
    }

    private static let csvDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()

    private static func csvDate(_ date: Date) -> String {
        csvDateFormatter.string(from: date)
    }

    private static func escapeCSV(_ field: String) -> String {
        let needsQuoting = field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r")
        if needsQuoting {
            let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return field
    }

    // MARK: - Markdown

    private static func makeMarkdown(areas: [Area], projects: [Project], todos: [Todo]) -> Data {
        var lines: [String] = []
        lines.append("# Tally 导出")
        lines.append("")
        lines.append("导出时间：\(markdownDate(.now))")
        lines.append("")

        let mdDateFormatter = DateFormatter()
        mdDateFormatter.dateFormat = "yyyy-MM-dd"
        mdDateFormatter.locale = Locale(identifier: "en_US_POSIX")
        mdDateFormatter.timeZone = .current
        func md(_ date: Date?) -> String {
            guard let date else { return "" }
            return mdDateFormatter.string(from: date)
        }

        let sortedAreas = areas.sorted { $0.sortOrder < $1.sortOrder }
        let sortedProjects = projects.sorted { $0.sortOrder < $1.sortOrder }
        let sortedTodos = todos.sorted { $0.sortOrder < $1.sortOrder }

        var consumedTodoIDs: Set<UUID> = []

        for area in sortedAreas {
            let areaDirectTodos = sortedTodos.filter { $0.area?.id == area.id && $0.project == nil }
            let areaProjects = sortedProjects.filter { $0.area?.id == area.id }
            let projectsWithTodos = areaProjects.filter { project in
                sortedTodos.contains { $0.project?.id == project.id }
            }
            guard !areaDirectTodos.isEmpty || !projectsWithTodos.isEmpty else { continue }

            lines.append("## \(area.title)")
            lines.append("")

            if !areaDirectTodos.isEmpty {
                for todo in areaDirectTodos {
                    appendTodo(todo, into: &lines, md: md)
                    consumedTodoIDs.insert(todo.id)
                }
                lines.append("")
            }

            for project in projectsWithTodos {
                lines.append("### \(project.title)")
                lines.append("")
                let projectTodos = sortedTodos.filter { $0.project?.id == project.id }
                for todo in projectTodos {
                    appendTodo(todo, into: &lines, md: md)
                    consumedTodoIDs.insert(todo.id)
                }
                lines.append("")
            }
        }

        let standaloneProjects = sortedProjects.filter { $0.area == nil }
        for project in standaloneProjects {
            let projectTodos = sortedTodos.filter { $0.project?.id == project.id }
            guard !projectTodos.isEmpty else { continue }
            lines.append("## \(project.title)")
            lines.append("")
            for todo in projectTodos {
                appendTodo(todo, into: &lines, md: md)
                consumedTodoIDs.insert(todo.id)
            }
            lines.append("")
        }

        let ungrouped = sortedTodos.filter { !consumedTodoIDs.contains($0.id) }
        if !ungrouped.isEmpty {
            lines.append("## 未归类")
            lines.append("")
            for todo in ungrouped {
                appendTodo(todo, into: &lines, md: md)
            }
            lines.append("")
        }

        return Data(lines.joined(separator: "\n").utf8)
    }

    private static func appendTodo(_ todo: Todo, into lines: inout [String], md: (Date?) -> String) {
        let checkbox = todo.status == .completed ? "- [x]" : "- [ ]"
        var line = "\(checkbox) \(todo.title)"

        var meta: [String] = []
        let when = md(todo.whenDate)
        if !when.isEmpty { meta.append("📅 \(when)") }
        let deadline = md(todo.deadline)
        if !deadline.isEmpty { meta.append("⏰ \(deadline)") }
        let completed = md(todo.completedDate)
        if !completed.isEmpty { meta.append("✅ \(completed)") }
        if !meta.isEmpty {
            line += "  " + meta.joined(separator: " ")
        }
        lines.append(line)

        if !todo.notes.isEmpty {
            let noteLines = todo.notes.split(separator: "\n", omittingEmptySubsequences: false)
            for noteLine in noteLines {
                lines.append("    > \(noteLine)")
            }
        }

        if !todo.checklist.isEmpty {
            let sortedChecklist = todo.checklist.sorted { $0.sortOrder < $1.sortOrder }
            for item in sortedChecklist {
                let mark = item.isDone ? "- [x]" : "- [ ]"
                let suffix = item.isCancelled ? " ~~(已取消)~~" : ""
                lines.append("    \(mark) \(item.title)\(suffix)")
            }
        }

        if !todo.tags.isEmpty {
            let tagTitles = todo.tags
                .sorted { $0.sortOrder < $1.sortOrder }
                .map { "#\($0.title)" }
                .joined(separator: " ")
            lines.append("    \(tagTitles)")
        }
    }

    private static let markdownExportFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()

    private static func markdownDate(_ date: Date) -> String {
        markdownExportFormatter.string(from: date)
    }
}
