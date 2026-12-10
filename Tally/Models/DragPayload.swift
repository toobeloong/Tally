import Foundation

/// 拖拽载荷：用带前缀的字符串区分被拖动的对象。
/// 兼容早期只有项目拖拽时使用的裸 UUID 载荷（视为项目）。
enum DragPayload: Equatable {
    case project(UUID)
    case todo(UUID)

    private static let projectPrefix = "project:"
    private static let todoPrefix = "todo:"

    var rawValue: String {
        switch self {
        case .project(let id):
            Self.projectPrefix + id.uuidString
        case .todo(let id):
            Self.todoPrefix + id.uuidString
        }
    }

    init?(rawValue: String) {
        if rawValue.hasPrefix(Self.projectPrefix) {
            let rest = String(rawValue.dropFirst(Self.projectPrefix.count))
            guard let id = UUID(uuidString: rest) else { return nil }
            self = .project(id)
        } else if rawValue.hasPrefix(Self.todoPrefix) {
            let rest = String(rawValue.dropFirst(Self.todoPrefix.count))
            guard let id = UUID(uuidString: rest) else { return nil }
            self = .todo(id)
        } else if let id = UUID(uuidString: rawValue) {
            self = .project(id)
        } else {
            return nil
        }
    }
}
