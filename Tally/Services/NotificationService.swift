import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    private init() {}

    // MARK: - 授权

    func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    // MARK: - 调度

    func schedule(for todo: Todo) async {
        let id = "todo-reminder-\(todo.id.uuidString)"

        guard let reminderDate = todo.reminderDate else {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            return
        }

        // 过期提醒不再调度，并清理已存在的请求，避免残留。
        if reminderDate <= Date.now {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            return
        }

        center.removePendingNotificationRequests(withIdentifiers: [id])

        let content = UNMutableNotificationContent()
        content.title = todo.title.isEmpty ? "任务提醒" : todo.title
        if todo.notes.isEmpty {
            content.body = "该完成这项任务了"
        } else {
            let trimmed = todo.notes
            content.body = trimmed.count <= 120 ? trimmed : String(trimmed.prefix(120))
        }
        content.sound = .default
        content.userInfo = ["todoID": todo.id.uuidString]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reminderDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        do {
            try await center.add(request)
        } catch {
            // 调度失败时静默忽略，避免阻塞 UI；下次变更会重新尝试。
        }
    }

    func cancel(todoID: UUID) async {
        let id = "todo-reminder-\(todoID.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [id])
    }

    func rescheduleAll(todos: [Todo]) async {
        for todo in todos {
            await schedule(for: todo)
        }
    }
}
