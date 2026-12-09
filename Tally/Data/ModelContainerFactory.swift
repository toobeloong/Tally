import Foundation
import SwiftData

enum StorageMode: String, CaseIterable, Identifiable, Sendable {
    case local
    case cloudKit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .local: "仅本机"
        case .cloudKit: "iCloud 同步"
        }
    }

    var detail: String {
        switch self {
        case .local: "数据保存在当前设备，不参与同步。"
        case .cloudKit: "通过 iCloud 在你的设备间同步。需要付费 Apple Developer 账号并在工程中启用 iCloud capability；不可用时自动回退为仅本机。"
        }
    }
}

enum ModelContainerFactory {
    static let shared: ModelContainer = makeResilientContainer()

    static let schema = Schema([
        Todo.self,
        Project.self,
        Area.self,
        Tag.self,
        ChecklistItem.self
    ])

    static let storageModeKey = "FlowTask.storageMode"

    static var mode: StorageMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: storageModeKey) else { return .local }
            return StorageMode(rawValue: raw) ?? .local
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storageModeKey)
        }
    }

    static func makeContainer(mode: StorageMode = ModelContainerFactory.mode, inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        switch mode {
        case .local:
            #if os(macOS)
            configuration = try macLocalConfiguration(inMemory: inMemory)
            #else
            configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory,
                cloudKitDatabase: .none
            )
            #endif
        case .cloudKit:
            // `.automatic` 在 entitlement 缺失时不会崩溃，但会降级为本地存储。
            configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory,
                cloudKitDatabase: .automatic
            )
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    #if os(macOS)
    /// 非沙盒应用默认会把 SwiftData store 放在 Application Support 根目录的
    /// default.store，与其他 SwiftData 应用共享同一文件，极易互相踩踏。
    /// 这里固定到 Tally/ 专属子目录，并把旧版遗留的 store 一次性迁移过来。
    private static func macLocalConfiguration(inMemory: Bool) throws -> ModelConfiguration {
        guard !inMemory else {
            return ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        let fileManager = FileManager.default
        let supportURL = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let tallyDirectory = supportURL.appendingPathComponent("Tally", isDirectory: true)
        try fileManager.createDirectory(at: tallyDirectory, withIntermediateDirectories: true)
        let storeURL = tallyDirectory.appendingPathComponent("Tally.store")
        migrateLegacyStoreIfNeeded(from: supportURL, to: storeURL)
        return ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
    }

    private static func migrateLegacyStoreIfNeeded(from supportURL: URL, to storeURL: URL) {
        let fileManager = FileManager.default
        guard !fileManager.fileExists(atPath: storeURL.path) else { return }
        let legacyURL = supportURL.appendingPathComponent("default.store")
        guard fileManager.fileExists(atPath: legacyURL.path) else { return }
        for suffix in ["", "-wal", "-shm"] {
            let source = URL(fileURLWithPath: legacyURL.path + suffix)
            let destination = URL(fileURLWithPath: storeURL.path + suffix)
            guard fileManager.fileExists(atPath: source.path) else { continue }
            try? fileManager.copyItem(at: source, to: destination)
        }
    }
    #endif

    /// 启动时使用：磁盘容器失败则退回内存容器，保证应用仍可打开。
    static func makeResilientContainer() -> ModelContainer {
        do {
            return try makeContainer()
        } catch {
            assertionFailure("磁盘容器创建失败，退回内存容器：\(error)")
            do {
                return try makeContainer(inMemory: true)
            } catch {
                fatalError("内存容器也无法创建，SwiftData 环境不可用：\(error)")
            }
        }
    }

    /// 单测专用：独立的内存容器，避免污染真实数据库。
    static func makeInMemoryContainer() throws -> ModelContainer {
        try makeContainer(mode: .local, inMemory: true)
    }
}
