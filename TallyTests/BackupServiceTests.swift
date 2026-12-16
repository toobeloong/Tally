import Foundation
import Testing
import SwiftData
@testable import Tally

@Suite("定时备份")
@MainActor
struct BackupServiceTests {
    private enum TestError: Error {
        case missingDefaultsSuite
    }

    private let container: ModelContainer
    private let service: BackupService
    private let directory: URL

    init() throws {
        container = try ModelContainerFactory.makeInMemoryContainer()
        let suiteName = "TallyBackupTests-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw TestError.missingDefaultsSuite
        }
        service = BackupService(defaults: defaults)
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("TallyBackupTests-\(UUID().uuidString)", isDirectory: true)
        service.directoryPath = directory.path
        service.isEnabled = true
        service.interval = .daily
    }

    @Test("备份文件名按天命名")
    func fileNameUsesDayGranularity() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 15)) ?? .now
        #expect(BackupService.fileName(for: date) == "Tally备份-2026-12-08.json")
    }

    @Test("同一天多次备份覆盖同一文件且内容为最新")
    func sameDayBackupsOverwrite() throws {
        let calendar = Calendar.current
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 21)) ?? .now

        let firstURL = try service.backupNow(using: container.mainContext, now: morning)
        container.mainContext.insert(Todo(title: "下午新增的任务"))
        try container.mainContext.save()
        let secondURL = try service.backupNow(using: container.mainContext, now: evening)

        #expect(firstURL == secondURL)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files.count == 1)

        let data = try Data(contentsOf: secondURL)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("下午新增的任务"))
    }

    @Test("未启用时不到期，启用后按周期到期")
    func dueFollowsInterval() throws {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now

        service.isEnabled = false
        #expect(service.isDue(now: start) == false)

        service.isEnabled = true
        service.interval = .hourly
        #expect(service.isDue(now: start))
        _ = try service.backupNow(using: container.mainContext, now: start)
        #expect(service.isDue(now: start.addingTimeInterval(3_599)) == false)
        #expect(service.isDue(now: start.addingTimeInterval(3_600)))

        service.interval = .weekly
        #expect(service.isDue(now: start.addingTimeInterval(604_799)) == false)
        #expect(service.isDue(now: start.addingTimeInterval(604_800)))
    }

    @Test("跨天备份生成新文件")
    func differentDaysCreateNewFiles() throws {
        let calendar = Calendar.current
        let dayOne = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now
        let dayTwo = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 9)) ?? .now

        let firstURL = try service.backupNow(using: container.mainContext, now: dayOne)
        let secondURL = try service.backupNow(using: container.mainContext, now: dayTwo)

        #expect(firstURL != secondURL)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files.count == 2)
    }

    @Test("备份文件名可解析回日期")
    func parseFileNameDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let expected = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8))
        #expect(BackupService.date(fromFileName: "Tally备份-2026-12-08.json") == expected)
        #expect(BackupService.date(fromFileName: "notes.txt") == nil)
        #expect(BackupService.date(fromFileName: "Tally备份-无效.json") == nil)
    }

    @Test("超过 7 天的备份在下次备份时被清理")
    func oldBackupsArePruned() throws {
        let calendar = Calendar.current
        let oldDay = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 9)) ?? .now
        let recentDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 9)) ?? .now
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now

        _ = try service.backupNow(using: container.mainContext, now: oldDay)
        _ = try service.backupNow(using: container.mainContext, now: recentDay)
        _ = try service.backupNow(using: container.mainContext, now: today)

        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
        #expect(files == ["Tally备份-2026-12-05.json", "Tally备份-2026-12-08.json"])
    }

    @Test("恰好第 7 天前的备份被清理")
    func boundaryDayIsPruned() throws {
        let calendar = Calendar.current
        let boundary = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9)) ?? .now
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now

        _ = try service.backupNow(using: container.mainContext, now: boundary)
        _ = try service.backupNow(using: container.mainContext, now: today)

        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files == ["Tally备份-2026-12-08.json"])
    }

    @Test("清理只影响备份文件，不删除目录中的其他文件")
    func pruningLeavesUnrelatedFiles() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let oldBackup = directory.appendingPathComponent("Tally备份-2026-01-01.json")
        let note = directory.appendingPathComponent("note.txt")
        try Data("x".utf8).write(to: oldBackup)
        try Data("x".utf8).write(to: note)

        let today = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9)) ?? .now
        _ = try service.backupNow(using: container.mainContext, now: today)

        #expect(!FileManager.default.fileExists(atPath: oldBackup.path))
        #expect(FileManager.default.fileExists(atPath: note.path))
    }
}
