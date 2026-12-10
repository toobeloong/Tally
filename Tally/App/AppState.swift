import SwiftData
import SwiftUI

@MainActor
@Observable
final class AppState {
    var selection: SidebarSelection? = .bucket(.today)
    var selectedTodoID: UUID?
    var selectedTodoIDs: Set<UUID> = []
    var searchText: String = ""
    var showingQuickEntry: Bool = false
    var showingStatistics: Bool = false
    var showingSettings: Bool = false
    var expandedAreaIDs: Set<UUID> = []
    var errorMessage: String?

    var themePreset: ThemePreset = ThemePreset.stored {
        didSet {
            #if DEBUG
            if suppressThemePersistence { return }
            #endif
            themePreset.store()
        }
    }

    /// 是否自动隐藏较早完成的任务。
    var hideCompletedEnabled: Bool = AppState.storedHideCompletedEnabled {
        didSet {
            #if DEBUG
            if suppressSettingsPersistence { return }
            #endif
            UserDefaults.standard.set(hideCompletedEnabled, forKey: Self.hideCompletedKey)
        }
    }

    /// 完成超过多少天后隐藏，默认 7 天。
    var hideCompletedDays: Int = AppState.storedHideCompletedDays {
        didSet {
            let clamped = min(max(hideCompletedDays, 1), 365)
            if clamped != hideCompletedDays {
                hideCompletedDays = clamped
                return
            }
            #if DEBUG
            if suppressSettingsPersistence { return }
            #endif
            UserDefaults.standard.set(hideCompletedDays, forKey: Self.hideCompletedDaysKey)
        }
    }

    /// 本次使用中临时显示全部已完成任务，跳过自动隐藏。
    var showAllCompleted: Bool = false

    static let hideCompletedKey = "FlowTask.hideCompletedEnabled"
    static let hideCompletedDaysKey = "FlowTask.hideCompletedDays"

    static var storedHideCompletedEnabled: Bool {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: hideCompletedKey) != nil else { return true }
        return defaults.bool(forKey: hideCompletedKey)
    }

    static var storedHideCompletedDays: Int {
        let stored = UserDefaults.standard.integer(forKey: hideCompletedDaysKey)
        return stored > 0 ? stored : 7
    }

    /// 判断某条任务是否应按「自动隐藏已完成」设置从列表中移除。搜索时不过滤。
    func hidesCompleted(_ todo: Todo, now: Date = .now) -> Bool {
        guard hideCompletedEnabled, !showAllCompleted else { return false }
        return todo.isHiddenCompleted(days: hideCompletedDays, now: now)
    }

    #if DEBUG
    private var debugAreaName: String?
    private var debugProjectName: String?
    private var debugTodoTitle: String?
    private var suppressThemePersistence = false
    private var suppressSettingsPersistence = false
    #endif

    var activeSelection: SidebarSelection {
        selection ?? .bucket(.today)
    }

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init() {
        #if DEBUG
        applyDebugLaunchOverrides()
        #endif
    }

    #if DEBUG
    private func applyDebugLaunchOverrides() {
        let environment = ProcessInfo.processInfo.environment
        if environment["TALLY_OPEN_SETTINGS"] == "1" { showingSettings = true }
        if environment["TALLY_OPEN_STATISTICS"] == "1" { showingStatistics = true }
        debugAreaName = environment["TALLY_SELECT_AREA"]
        debugProjectName = environment["TALLY_SELECT_PROJECT"]
        debugTodoTitle = environment["TALLY_SELECT_TODO"]
        if let themeName = environment["TALLY_THEME"], let preset = ThemePreset(rawValue: themeName) {
            suppressThemePersistence = true
            themePreset = preset
        }
        if let bucketName = environment["TALLY_SELECT_BUCKET"], let bucket = WhenBucket(rawValue: bucketName) {
            selection = .bucket(bucket)
        }
        if environment["TALLY_SHOW_ALL_COMPLETED"] == "1" {
            showAllCompleted = true
        }
        if let rawDays = environment["TALLY_HIDE_COMPLETED_DAYS"], let days = Int(rawDays) {
            suppressSettingsPersistence = true
            hideCompletedDays = days
        }
    }

    func resolveDebugSelection(in context: ModelContext) {
        if let name = debugAreaName, !name.isEmpty {
            let descriptor = FetchDescriptor<Area>(predicate: #Predicate { $0.title == name })
            if let area = try? context.fetch(descriptor).first {
                selection = .area(area.id)
            }
        }
        if let name = debugProjectName, !name.isEmpty {
            let descriptor = FetchDescriptor<Project>(predicate: #Predicate { $0.title == name })
            if let project = try? context.fetch(descriptor).first {
                selection = .project(project.id)
            }
        }
        if let title = debugTodoTitle, !title.isEmpty {
            let descriptor = FetchDescriptor<Todo>(predicate: #Predicate { $0.title == title })
            if let todo = try? context.fetch(descriptor).first {
                let todoID = todo.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    self.selectedTodoID = todoID
                }
            }
        }
    }
    #endif
}
