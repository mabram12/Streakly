import Foundation
import UserNotifications

/// Schedules repeating local reminders for habits. No server needed.
enum NotificationScheduler {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func identifiers(for id: UUID) -> [String] {
        ["habit-\(id.uuidString)-daily"] + (1...7).map { "habit-\(id.uuidString)-\($0)" }
    }

    static func cancel(habitID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers(for: habitID))
    }

    static func schedule(for habit: Habit) async {
        cancel(habitID: habit.id)
        guard let reminder = habit.reminder, !habit.archived else { return }
        guard await requestAuthorization() else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(habit.emoji) \(habit.name)"
        content.body = messages.randomElement()!
        content.sound = .default

        let center = UNUserNotificationCenter.current()
        switch habit.schedule {
        case .daily, .timesPerWeek:
            var c = DateComponents()
            c.hour = reminder.hour
            c.minute = reminder.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "habit-\(habit.id.uuidString)-daily", content: content, trigger: trigger))
        case .weekdays(let days):
            for day in days {
                var c = DateComponents()
                c.weekday = day
                c.hour = reminder.hour
                c.minute = reminder.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: "habit-\(habit.id.uuidString)-\(day)", content: content, trigger: trigger))
            }
        }
    }

    /// Re-creates every reminder, e.g. after the user turns notifications back on.
    static func rescheduleAll(_ habits: [Habit]) async {
        for h in habits { await schedule(for: h) }
    }

    private static let messages = [
        "Keep your streak alive 🔥",
        "A tiny step today counts.",
        "Future you says thanks.",
        "Two minutes is enough to start.",
        "Don't break the chain!",
    ]
}
