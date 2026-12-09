import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppState.self) private var appState
    @State private var pendingStatistics = false

    var body: some View {
        @Bindable var state = appState

        Group {
            #if os(iOS)
            NavigationSplitView {
                SidebarView()
            } detail: {
                NavigationStack {
                    TodoListView()
                        .navigationDestination(item: $state.selectedTodoID) { id in
                            TodoDetailDestination(todoID: id)
                        }
                }
            }
            #else
            NavigationSplitView {
                SidebarView()
                    .navigationSplitViewColumnWidth(min: 220, ideal: Theme.sidebarWidth, max: 320)
            } content: {
                TodoListView()
                    .navigationSplitViewColumnWidth(min: 320, ideal: Theme.contentIdealWidth, max: 560)
            } detail: {
                TodoDetailView()
                    .navigationSplitViewColumnWidth(min: 340, ideal: Theme.detailIdealWidth)
            }
            .navigationSplitViewStyle(.balanced)
            .frame(minWidth: 900, minHeight: 600)
            #endif
        }
        .searchable(text: $state.searchText, placement: .automatic, prompt: "搜索任务")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if !showsAreaOverview {
                    Button {
                        state.showingQuickEntry = true
                    } label: {
                        Label("新建任务", systemImage: "plus")
                    }
                    .keyboardShortcut("n", modifiers: [.command])
                }
            }
        }
        .alert("出错了", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
        .sheet(isPresented: $state.showingQuickEntry) {
            QuickEntryView()
        }
        .sheet(isPresented: $state.showingSettings, onDismiss: {
            if pendingStatistics {
                pendingStatistics = false
                state.showingStatistics = true
            }
        }) {
            SettingsView(onOpenStatistics: {
                pendingStatistics = true
            })
        }
        .sheet(isPresented: $state.showingStatistics) {
            StatisticsView()
        }
    }

    private var showsAreaOverview: Bool {
        guard !appState.isSearching else { return false }
        switch appState.activeSelection {
        case .area, .project: return true
        default: return false
        }
    }
}
