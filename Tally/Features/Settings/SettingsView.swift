import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var todos: [Todo]
    @Query private var projects: [Project]
    @Query private var areas: [Area]
    @Query private var tags: [Tag]

    var onOpenStatistics: (() -> Void)? = nil

    @State private var exportFormat: ExportFormat = .json
    @State private var exportRange: ExportTimeRange = .all
    @State private var exportField: ExportDateField = .created
    @State private var customStart: Date = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var customEnd: Date = .now
    @State private var showingExporter = false
    @State private var exportError: String?
    @State private var exportDocument: ExportDocument?
    @State private var importMode: ImportMode = .merge
    @State private var showingImporter = false
    @State private var importSummaryMessage: String?
    @State private var importSummaryTitle = "导入结果"
    @State private var showingImportSummary = false
    @State private var duplicateSummary: DuplicateCleaner.Summary?
    @State private var showingDuplicateConfirm = false
    @State private var hasAppeared = false
    @State private var exportPressing = false
    @State private var importPressing = false
    @State private var storageModeNeedsRestart = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    appearanceSection
                    completedSection
                    storageSection
                    exportSection
                    #if os(macOS)
                    backupSection
                    #endif
                    importSection
                    maintenanceSection
                    statisticsSection
                    aboutSection
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .opacity(hasAppeared || reduceMotion ? 1 : 0)
                .offset(y: hasAppeared || reduceMotion ? 0 : 8)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: hasAppeared)
            }
            .background(theme.windowBackground.ignoresSafeArea())
            .navigationTitle("设置")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .onAppear {
                if !hasAppeared { hasAppeared = true }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: exportDocument,
                contentType: exportFormat.contentType,
                defaultFilename: defaultFilename
            ) { result in
                switch result {
                case .success:
                    exportError = nil
                case .failure(let error):
                    exportError = error.localizedDescription
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .alert(importSummaryTitle, isPresented: $showingImportSummary) {
                Button("好", role: .cancel) { importSummaryMessage = nil }
            } message: {
                Text(importSummaryMessage ?? "")
            }
        }
    }

    // MARK: - 外观

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("外观")

            HStack(spacing: 10) {
                ForEach(ThemePreset.allCases) { preset in
                    ThemeOptionCard(preset: preset, isSelected: appState.themePreset == preset) {
                        withAnimation(reduceMotion ? nil : .snappy) {
                            appState.themePreset = preset
                        }
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    // MARK: - 已完成任务

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("已完成任务")

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(
                    get: { appState.hideCompletedEnabled },
                    set: { appState.hideCompletedEnabled = $0 }
                )) {
                    Text("自动隐藏较早完成的任务")
                        .font(Theme.bodyFont)
                }
                .toggleStyle(.switch)
                .accessibilityIdentifier("hide-completed-toggle")

                if appState.hideCompletedEnabled {
                    Stepper(value: Binding(
                        get: { appState.hideCompletedDays },
                        set: { appState.hideCompletedDays = $0 }
                    ), in: 1...90) {
                        Text("完成超过 \(appState.hideCompletedDays) 天后隐藏")
                            .font(Theme.captionFont)
                    }
                    .accessibilityIdentifier("hide-completed-days")
                }

                Text("被隐藏的任务仍会保留，可在列表底部临时显示全部。")
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    // MARK: - 存储

    private var storageModeBinding: Binding<StorageMode> {
        Binding(
            get: { ModelContainerFactory.mode },
            set: { newValue in
                guard newValue != ModelContainerFactory.mode else { return }
                ModelContainerFactory.mode = newValue
                storageModeNeedsRestart = true
            }
        )
    }

    private var storageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("存储与同步")

            VStack(alignment: .leading, spacing: 10) {
                Picker("存储模式", selection: storageModeBinding) {
                    ForEach(StorageMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Text(ModelContainerFactory.mode.detail)
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if storageModeNeedsRestart {
                    Label("重启应用后生效", systemImage: "arrow.clockwise")
                        .font(Theme.captionFont)
                        .foregroundStyle(.orange)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    // MARK: - 导出

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("数据导出")

            VStack(alignment: .leading, spacing: 10) {
                Text("选择格式后点击导出，将保存到文件。")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)

                Picker("格式", selection: $exportFormat) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }
                #if os(iOS)
                .pickerStyle(.segmented)
                #else
                .pickerStyle(.segmented)
                #endif

                Picker("时间段", selection: $exportRange) {
                    ForEach(ExportTimeRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .pickerStyle(.segmented)

                if exportRange == .custom {
                    HStack(spacing: 12) {
                        DatePicker("开始", selection: $customStart, displayedComponents: .date)
                        DatePicker("结束", selection: $customEnd, displayedComponents: .date)
                    }
                    .font(Theme.captionFont)
                }

                if exportRange != .all {
                    HStack {
                        Text("筛选依据")
                            .font(Theme.captionFont)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("筛选依据", selection: $exportField) {
                            ForEach(ExportDateField.allCases) { field in
                                Text(field.title).tag(field)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                }

                Button {
                    exportData()
                } label: {
                    Label("导出为 \(exportFormat.title)", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .scaleEffect(exportPressing && !reduceMotion ? 0.97 : 1.0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: exportPressing)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in exportPressing = true }
                        .onEnded { _ in exportPressing = false }
                )

                if let exportError {
                    Text(exportError)
                        .font(Theme.captionFont)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    // MARK: - 定时备份

    #if os(macOS)
    private var backupService: BackupService { BackupService.shared }

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("定时备份")

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(
                    get: { backupService.isEnabled },
                    set: { backupService.isEnabled = $0 }
                )) {
                    Text("启用定时备份")
                        .font(Theme.bodyFont)
                }
                .toggleStyle(.switch)

                if backupService.isEnabled {
                    Picker("备份周期", selection: Binding(
                        get: { backupService.interval },
                        set: { backupService.interval = $0 }
                    )) {
                        ForEach(BackupInterval.allCases) { interval in
                            Text(interval.title).tag(interval)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("备份位置")
                                .font(Theme.captionFont)
                                .foregroundStyle(.secondary)
                            Text(backupService.directoryPath)
                                .font(Theme.microFont)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 8)
                        Button("选择文件夹") { chooseBackupDirectory() }
                            .controlSize(.small)
                    }

                    HStack {
                        Text("上次备份")
                            .font(Theme.captionFont)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(lastBackupLabel)
                            .font(Theme.microFont)
                            .foregroundStyle(.secondary)
                    }
                }

                Text("备份为 JSON 文件，以日期命名（Tally备份-yyyy-MM-dd.json），同一天内重复备份会覆盖当天文件。仅在应用运行期间执行。")
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    try? backupService.backupNow(using: modelContext)
                } label: {
                    Label("立即备份", systemImage: "clock.arrow.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                if let error = backupService.lastError {
                    Text(error)
                        .font(Theme.captionFont)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    private var lastBackupLabel: String {
        guard let date = backupService.lastBackupDate else { return "尚未备份" }
        return date.formatted(.dateTime.year().month().day().hour().minute())
    }

    private func chooseBackupDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        if panel.runModal() == .OK, let url = panel.url {
            backupService.directoryPath = url.path
        }
    }
    #endif

    // MARK: - 导入

    private var importSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("数据导入")

            VStack(alignment: .leading, spacing: 10) {
                Text("从 Tally 导出的 JSON 备份恢复区域、项目、标签与任务。")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)

                Picker("导入方式", selection: $importMode) {
                    ForEach(ImportMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Text(importMode == .replace ? "替换会先清空现有全部数据，适合换机恢复。" : "合并会按 id 去重，只补充缺失的数据。")
                    .font(Theme.microFont)
                    .foregroundStyle(importMode == .replace ? Color.red : Color.secondary)

                Button {
                    showingImporter = true
                } label: {
                    Label("从 JSON 备份导入", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .scaleEffect(importPressing && !reduceMotion ? 0.97 : 1.0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: importPressing)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in importPressing = true }
                        .onEnded { _ in importPressing = false }
                )
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let summary = try ImportService.importBackup(data: data, into: modelContext, mode: importMode)
                importSummaryTitle = "导入完成"
                importSummaryMessage = summary.message
            } catch {
                importSummaryTitle = "导入失败"
                importSummaryMessage = error.localizedDescription
            }
        case .failure(let error):
            importSummaryTitle = "导入失败"
            importSummaryMessage = error.localizedDescription
        }
        showingImportSummary = true
    }

    // MARK: - 数据维护

    private var maintenanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("数据维护")

            VStack(alignment: .leading, spacing: 10) {
                Text("合并导入可能带入重复的任务、项目与区域。清理后每组保留最早创建的一条，任务与子项目会自动归到保留项下。")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    prepareDuplicateCleanup()
                } label: {
                    Label("清理重复数据", systemImage: "square.stack.3d.up.slash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("cleanup-duplicates")
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
        .alert("清理重复任务", isPresented: $showingDuplicateConfirm) {
            Button("取消", role: .cancel) {}
            Button("清理", role: .destructive) { runDuplicateCleanup() }
        } message: {
            Text(duplicateSummary?.message ?? "")
        }
    }

    private func prepareDuplicateCleanup() {
        do {
            duplicateSummary = try DuplicateCleaner.preview(context: modelContext)
            showingDuplicateConfirm = true
        } catch {
            importSummaryTitle = "检查失败"
            importSummaryMessage = error.localizedDescription
            showingImportSummary = true
        }
    }

    private func runDuplicateCleanup() {
        do {
            let summary = try DuplicateCleaner.removeDuplicates(context: modelContext)
            importSummaryTitle = "清理完成"
            if summary.totalRemovable > 0 {
                importSummaryMessage = "已清理 \(summary.removableTodos) 条任务、\(summary.removableProjects) 个项目、\(summary.removableAreas) 个区域。"
            } else {
                importSummaryMessage = "没有需要清理的数据。"
            }
        } catch {
            importSummaryTitle = "清理失败"
            importSummaryMessage = error.localizedDescription
        }
        showingImportSummary = true
    }

    // MARK: - 统计

    private var statisticsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("统计")

            Button {
                onOpenStatistics?()
                dismiss()
            } label: {
                HStack {
                    Image(systemName: "chart.bar")
                        .foregroundStyle(.tint)
                    Text("查看统计")
                        .font(Theme.bodyFont)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(Theme.captionFont)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("关于")

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "checklist")
                        .font(Theme.contentTitleFont)
                        .foregroundStyle(Color(hex: "#2D7AF9"))
                    Text("Tally")
                        .font(Theme.contentTitleFont)
                }

                Text("一个 Things 3 风格的任务管理器，基于 SwiftData 构建。")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider().padding(.vertical, 4)

                infoRow("版本", "1.0")
                infoRow("任务总数", "\(todos.count)")
                infoRow("项目数", "\(projects.count)")
                infoRow("区域数", "\(areas.count)")
                infoRow("标签数", "\(tags.count)")
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(theme.cardBackground)
            )
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(Theme.captionFont)
                .foregroundStyle(.primary)
        }
    }

    // MARK: - 导出逻辑

    private var defaultFilename: String {
        let rangeSuffix = exportRange == .all ? "" : "-\(exportRange.title)"
        return "Tally-导出\(rangeSuffix)-\(timestampForFilename()).\(exportFormat.fileExtension)"
    }

    private static let filenameFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()

    private func timestampForFilename() -> String {
        Self.filenameFormatter.string(from: .now)
    }

    private func exportData() {
        do {
            let filteredTodos = ExportService.filterTodos(
                todos,
                range: exportRange,
                field: exportField,
                customStart: customStart,
                customEnd: customEnd
            )
            let data = try ExportService.makeData(
                format: exportFormat,
                areas: areas,
                projects: projects,
                tags: tags,
                todos: filteredTodos
            )
            exportDocument = ExportDocument(data: data)
            exportError = nil
            showingExporter = true
        } catch {
            exportError = error.localizedDescription
        }
    }
}

private struct ThemeOptionCard: View {
    let preset: ThemePreset
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: preset.systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(isSelected ? theme.accent : Color.secondary)
                Text(preset.title)
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(preset.subtitle)
                    .font(Theme.microFont)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .fill(isSelected ? theme.accent.opacity(0.12) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .strokeBorder(
                        isSelected ? theme.accent : Color.secondary.opacity(0.2),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isSelected)
        .accessibilityIdentifier("theme-\(preset.rawValue)")
    }
}
