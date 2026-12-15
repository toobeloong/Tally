import Foundation
import SwiftData

enum ImportMode: String, CaseIterable, Identifiable {
    case merge
    case replace

    var id: String { rawValue }

    var title: String {
        switch self {
        case .merge: "合并"
        case .replace: "替换"
        }
    }
}

struct ImportSummary {
    var areas = 0
    var projects = 0
    var tags = 0
    var todos = 0
    var skippedTodos = 0
    var skippedProjects = 0

    var message: String {
        var text = "导入完成：区域 \(areas)、项目 \(projects)、标签 \(tags)、任务 \(todos)"
        if skippedTodos > 0 || skippedProjects > 0 {
            text += "；跳过已存在任务 \(skippedTodos) 个、项目 \(skippedProjects) 个"
        }
        return text
    }
}

enum ImportError: LocalizedError {
    case invalidFormat
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidFormat: "文件不是有效的 Tally 备份"
        case .unsupportedVersion(let version): "备份版本 \(version) 暂不支持"
        }
    }
}

enum ImportService {
    private struct BackupPayload: Decodable {
        var schemaVersion: Int
        var areas: [AreaDTO]
        var projects: [ProjectDTO]
        var tags: [TagDTO]
        var todos: [TodoDTO]
    }

    private struct AreaDTO: Decodable {
        var id: UUID
        var title: String
        var notes: String?
        var sortOrder: Double?
    }

    private struct ProjectDTO: Decodable {
        var id: UUID
        var title: String
        var notes: String?
        var colorHex: String?
        var sortOrder: Double?
        var isArchived: Bool?
        var areaID: UUID?
        var parentID: UUID?
    }

    private struct TagDTO: Decodable {
        var id: UUID?
        var title: String
        var colorHex: String?
        var sortOrder: Double?
    }

    private struct ChecklistItemDTO: Decodable {
        var title: String
        var isDone: Bool?
        var sortOrder: Double?
        var cancelledDate: Date?
    }

    private struct TodoDTO: Decodable {
        var id: UUID
        var title: String
        var notes: String?
        var status: String?
        var createdDate: Date?
        var modifiedDate: Date?
        var completedDate: Date?
        var whenDate: Date?
        var deadline: Date?
        var isSomeday: Bool?
        var isDeferred: Bool?
        var sortOrder: Double?
        var reminderDate: Date?
        var projectTitle: String?
        var areaTitle: String?
        var projectID: UUID?
        var areaID: UUID?
        var repeatRule: RepeatRule?
        var repeatSeriesID: UUID?
        var checklist: [ChecklistItemDTO]?
        var tagTitles: [String]?
    }

    static func importBackup(data: Data, into context: ModelContext, mode: ImportMode) throws -> ImportSummary {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let payload: BackupPayload
        do {
            payload = try decoder.decode(BackupPayload.self, from: data)
        } catch {
            throw ImportError.invalidFormat
        }
        guard payload.schemaVersion <= 2 else {
            throw ImportError.unsupportedVersion(payload.schemaVersion)
        }

        if mode == .replace {
            try deleteAll(in: context)
        }

        var summary = ImportSummary()

        var areasByID: [UUID: Area] = [:]
        var areasByTitle: [String: Area] = [:]
        for area in try context.fetch(FetchDescriptor<Area>()) {
            areasByID[area.id] = area
            areasByTitle[area.title] = area
        }
        for dto in payload.areas {
            guard areasByID[dto.id] == nil else { continue }
            if let existing = areasByTitle[dto.title] {
                areasByID[dto.id] = existing
                continue
            }
            let area = Area(title: dto.title, notes: dto.notes ?? "", sortOrder: dto.sortOrder ?? 0)
            area.id = dto.id
            context.insert(area)
            areasByID[dto.id] = area
            areasByTitle[dto.title] = area
            summary.areas += 1
        }

        var projectsByID: [UUID: Project] = [:]
        var projectsByTitle: [String: Project] = [:]
        for project in try context.fetch(FetchDescriptor<Project>()) {
            projectsByID[project.id] = project
            projectsByTitle[project.title] = project
        }
        var newProjects: [(Project, ProjectDTO)] = []
        for dto in payload.projects {
            guard projectsByID[dto.id] == nil else {
                summary.skippedProjects += 1
                continue
            }
            if let existing = projectsByTitle[dto.title] {
                projectsByID[dto.id] = existing
                summary.skippedProjects += 1
                continue
            }
            let project = Project(
                title: dto.title,
                notes: dto.notes ?? "",
                colorHex: dto.colorHex ?? "#2D7AF9",
                area: dto.areaID.flatMap { areasByID[$0] },
                sortOrder: dto.sortOrder ?? 0
            )
            project.id = dto.id
            project.isArchived = dto.isArchived ?? false
            context.insert(project)
            projectsByID[dto.id] = project
            projectsByTitle[dto.title] = project
            newProjects.append((project, dto))
            summary.projects += 1
        }
        for (project, dto) in newProjects {
            if let parentID = dto.parentID {
                project.parent = projectsByID[parentID]
            }
        }

        var tagsByTitle: [String: Tag] = [:]
        for tag in try context.fetch(FetchDescriptor<Tag>()) {
            tagsByTitle[tag.title] = tag
        }
        for dto in payload.tags {
            guard tagsByTitle[dto.title] == nil else { continue }
            let tag = Tag(title: dto.title, colorHex: dto.colorHex ?? "#8E8E93", sortOrder: dto.sortOrder ?? 0)
            if let id = dto.id {
                tag.id = id
            }
            context.insert(tag)
            tagsByTitle[dto.title] = tag
            summary.tags += 1
        }

        var existingTodoIDs = Set(try context.fetch(FetchDescriptor<Todo>()).map(\.id))
        var existingFingerprints = Set(try context.fetch(FetchDescriptor<Todo>()).compactMap { TodoFingerprint.make(for: $0) })
        for dto in payload.todos {
            guard !existingTodoIDs.contains(dto.id) else {
                summary.skippedTodos += 1
                continue
            }

            let project = dto.projectID.flatMap { projectsByID[$0] } ?? dto.projectTitle.flatMap { projectsByTitle[$0] }
            let area = dto.areaID.flatMap { areasByID[$0] }
                ?? dto.areaTitle.flatMap { areasByTitle[$0] }
                ?? project?.area

            let fingerprint: String? = dto.repeatRule == nil
                ? TodoFingerprint.make(
                    title: dto.title,
                    notes: dto.notes ?? "",
                    projectTitle: project?.title,
                    areaTitle: area?.title,
                    statusRaw: statusRaw(from: dto.status)
                )
                : nil
            if let fingerprint, existingFingerprints.contains(fingerprint) {
                summary.skippedTodos += 1
                continue
            }

            let todo = Todo(
                title: dto.title,
                notes: dto.notes ?? "",
                whenDate: dto.whenDate,
                deadline: dto.deadline,
                project: project,
                area: area,
                isSomeday: dto.isSomeday ?? false,
                sortOrder: dto.sortOrder ?? 0
            )
            todo.id = dto.id
            todo.statusRaw = statusRaw(from: dto.status)
            todo.createdDate = dto.createdDate ?? .now
            todo.modifiedDate = dto.modifiedDate ?? todo.createdDate
            todo.completedDate = dto.completedDate
            todo.isDeferred = dto.isDeferred ?? false
            todo.reminderDate = dto.reminderDate
            todo.repeatRule = dto.repeatRule
            todo.repeatSeriesID = dto.repeatSeriesID
            context.insert(todo)
            existingTodoIDs.insert(dto.id)
            if let fingerprint {
                existingFingerprints.insert(fingerprint)
            }

            for itemDTO in dto.checklist ?? [] {
                let item = ChecklistItem(
                    title: itemDTO.title,
                    isDone: itemDTO.isDone ?? false,
                    sortOrder: itemDTO.sortOrder ?? 0,
                    todo: todo
                )
                item.cancelledDate = itemDTO.cancelledDate
                context.insert(item)
            }

            let tagTitles = dto.tagTitles ?? []
            if !tagTitles.isEmpty {
                todo.tags = tagTitles.compactMap { tagsByTitle[$0] }
            }

            summary.todos += 1
        }

        try context.save()
        return summary
    }

    private static func statusRaw(from status: String?) -> Int {
        switch status {
        case "completed": TodoStatus.completed.rawValue
        case "canceled": TodoStatus.canceled.rawValue
        default: TodoStatus.open.rawValue
        }
    }

    private static func deleteAll(in context: ModelContext) throws {
        for todo in try context.fetch(FetchDescriptor<Todo>()) {
            context.delete(todo)
        }
        for project in try context.fetch(FetchDescriptor<Project>()) {
            context.delete(project)
        }
        for area in try context.fetch(FetchDescriptor<Area>()) {
            context.delete(area)
        }
        for tag in try context.fetch(FetchDescriptor<Tag>()) {
            context.delete(tag)
        }
        try context.save()
    }
}
