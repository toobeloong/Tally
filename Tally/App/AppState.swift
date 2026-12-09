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

    #if DEBUG
    private var debugAreaName: String?
    private var debugProjectName: String?
    private var debugTodoTitle: String?
    private var suppressThemePersistence = false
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
