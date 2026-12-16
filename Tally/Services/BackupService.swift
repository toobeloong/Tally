import Foundation
import SwiftData
import SwiftUI

enum BackupInterval: String, CaseIterable, Identifiable {
    case hourly
    case daily
    case weekly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hourly: "每小时"
        case .daily: "每天"
        case .weekly: "每周"
        }
    }

    var seconds: TimeInterval {
        switch self {
        case .hourly: 3_600
        case .daily: 86_400
        case .weekly: 604_800
        }
    }

    static let storageKey = "FlowTask.backupInterval"
}

enum BackupError: LocalizedError {
    case noContext

    var errorDescription: String? {
        switch self {
        case .noContext: "备份服务尚未启动"
        }
    }
}

@MainActor
@Observable
final class BackupService {
    static let shared = BackupService(defaults: .standard)

    static let enabledKey = "FlowTask.backupEnabled"
    static let directoryKey = "FlowTask.backupDirectory"
    static let lastBackupKey = "FlowTask.lastBackupDate"
    static let fileNamePrefix = "Tally备份"
    static let retentionDays = 7

    let defaults: UserDefaults

    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Self.enabledKey)
            if isEnabled {
                startTimerIfNeeded()
            } else {
                stopTimer()
            }
        }
    }

    var interval: BackupInterval {
        didSet {
            defaults.set(interval.rawValue, forKey: BackupInterval.storageKey)
        }
    }

    var directoryPath: String {
        didSet {
            defaults.set(directoryPath, forKey: Self.directoryKey)
        }
    }

    private(set) var lastBackupDate: Date? {
        didSet {
            if let lastBackupDate {
                defaults.set(lastBackupDate, forKey: Self.lastBackupKey)
            } else {
                defaults.removeObject(forKey: Self.lastBackupKey)
            }
        }
    }

    private(set) var lastError: String?

    private var timer: Timer?
    private weak var context: ModelContext?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Self.enabledKey)
        interval = BackupInterval(rawValue: defaults.string(forKey: BackupInterval.storageKey) ?? "") ?? .daily
        let storedDirectory = defaults.string(forKey: Self.directoryKey) ?? ""
        directoryPath = storedDirectory.isEmpty ? Self.defaultDirectory.path : storedDirectory
        lastBackupDate = defaults.object(forKey: Self.lastBackupKey) as? Date
    }

    static var defaultDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return documents.appendingPathComponent("Tally备份", isDirectory: true)
    }

    static func fileName(for date: Date) -> String {
        "\(fileNamePrefix)-\(dayFormatter.string(from: date)).json"
    }

    static func date(fromFileName name: String) -> Date? {
        let prefix = "\(fileNamePrefix)-"
        guard name.hasPrefix(prefix), name.hasSuffix(".json") else { return nil }
        let start = name.index(name.startIndex, offsetBy: prefix.count)
        let end = name.index(name.endIndex, offsetBy: -".json".count)
        guard start < end else { return nil }
        return dayFormatter.date(from: String(name[start..<end]))
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        return formatter
    }()

    func start(context: ModelContext) {
        self.context = context
        startTimerIfNeeded()
        performBackupIfNeeded()
    }

    func isDue(now: Date = .now) -> Bool {
        guard isEnabled else { return false }
        guard let lastBackupDate else { return true }
        return now.timeIntervalSince(lastBackupDate) >= interval.seconds
    }

    func performBackupIfNeeded(now: Date = .now) {
        guard isDue(now: now), let context else { return }
        do {
            _ = try backup(using: context, now: now)
            lastBackupDate = now
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    @discardableResult
    func backupNow(using context: ModelContext? = nil, now: Date = .now) throws -> URL {
        do {
            guard let ctx = context ?? self.context else { throw BackupError.noContext }
            let url = try backup(using: ctx, now: now)
            lastBackupDate = now
            lastError = nil
            return url
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    private func backup(using context: ModelContext, now: Date) throws -> URL {
        let areas = try context.fetch(FetchDescriptor<Area>())
        let projects = try context.fetch(FetchDescriptor<Project>())
        let tags = try context.fetch(FetchDescriptor<Tag>())
        let todos = try context.fetch(FetchDescriptor<Todo>())
        let data = try ExportService.makeData(
            format: .json,
            areas: areas,
            projects: projects,
            tags: tags,
            todos: todos
        )

        let directory = URL(fileURLWithPath: directoryPath, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(Self.fileName(for: now))
        try data.write(to: url, options: .atomic)
        pruneOldBackups(in: directory, now: now)
        return url
    }

    private func pruneOldBackups(in directory: URL, now: Date) {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retentionDays, to: now) else { return }
        let manager = FileManager.default
        guard let files = try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for file in files {
            guard let date = Self.date(fromFileName: file.lastPathComponent), date < cutoff else { continue }
            try? manager.removeItem(at: file)
        }
    }

    private func startTimerIfNeeded() {
        guard isEnabled, timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.performBackupIfNeeded()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}
