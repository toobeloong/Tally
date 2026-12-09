import SwiftUI
import SwiftData
import UserNotifications

struct ReminderSection: View {
    @Bindable var todo: Todo
    @Environment(\.modelContext) private var context
    @State private var status: UNAuthorizationStatus = .notDetermined

    private var hasReminder: Bool { todo.reminderDate != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("提醒")

            HStack {
                Toggle("开启提醒", isOn: Binding(
                    get: { hasReminder },
                    set: { newValue in handleToggle(newValue) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .font(Theme.captionFont)

            if hasReminder, status == .authorized {
                DatePicker(
                    "提醒时间",
                    selection: Binding(
                        get: { todo.reminderDate ?? Date.now },
                        set: { newDate in
                            todo.reminderDate = newDate
                            save()
                            Task { await NotificationService.shared.schedule(for: todo) }
                        }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .font(Theme.captionFont)
            }

            if status == .denied {
                Text("请在系统设置中允许通知")
                    .font(Theme.microFont)
                    .foregroundStyle(.red)
            }
        }
        .task {
            status = await NotificationService.shared.authorizationStatus()
        }
    }

    // MARK: - 交互

    private func handleToggle(_ on: Bool) {
        if on {
            Task {
                let granted = await NotificationService.shared.requestAuthorization()
                status = await NotificationService.shared.authorizationStatus()
                if granted {
                    todo.reminderDate = nextNineAM()
                    save()
                    await NotificationService.shared.schedule(for: todo)
                }
            }
        } else {
            todo.reminderDate = nil
            save()
            Task { await NotificationService.shared.cancel(todoID: todo.id) }
        }
    }

    private func nextNineAM() -> Date {
        let calendar = Calendar.current
        let now = Date.now
        if let nineToday = calendar.date(
            bySettingHour: 9, minute: 0, second: 0,
            of: now,
            matchingPolicy: .nextTime
        ), nineToday > now {
            return nineToday
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           let nineTomorrow = calendar.date(
               bySettingHour: 9, minute: 0, second: 0,
               of: tomorrow,
               matchingPolicy: .nextTime
           ) {
            return nineTomorrow
        }
        return now
    }

    private func save() {
        todo.modifiedDate = .now
        try? context.save()
    }
}
