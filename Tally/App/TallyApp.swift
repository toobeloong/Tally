import SwiftUI

@main
struct TallyApp: App {
    @State private var appState = AppState()
    private let container = ModelContainerFactory.shared

    private var theme: AppTheme {
        AppTheme(preset: appState.themePreset)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .environment(\.appTheme, theme)
                .tint(theme.accent)
                .preferredColorScheme(theme.colorScheme)
                .task {
                    DemoData.seedIfNeeded(context: container.mainContext)
                    DemoData.inheritProjectAreasIfNeeded(context: container.mainContext)
                    #if os(macOS)
                    BackupService.shared.start(context: container.mainContext)
                    #endif
                    #if DEBUG
                    appState.resolveDebugSelection(in: container.mainContext)
                    #endif
                }
                #if os(macOS)
                .background(MainWindowConfigurator())
                #endif
        }
        .modelContainer(container)
        #if os(macOS)
        .defaultSize(width: 1120, height: 740)
        #endif
    }
}
