import Foundation
import Observation
import SwiftUI
import UIKit

/// Holds every habit, saves them to disk and keeps reminders in sync.
@Observable
@MainActor
final class HabitStore {
    private(set) var habits: [Habit] = []
    private(set) var today: Day = .today
    var hasOnboarded: Bool {
        didSet { UserDefaults.standard.set(hasOnboarded, forKey: Keys.onboarded) }
    }

    private enum Keys {
        static let onboarded = "streakly.onboarded"
        static let widget = "streakly.widgetSnapshot"
    }

    /// App Group used to share the widget snapshot. Change it to match your own group
    /// when you add a widget extension (see README).
    static let appGroup = "group.com.example.streakly"

    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("habits.json")
    }()

    init() {
        hasOnboarded = UserDefaults.standard.bool(forKey: Keys.onboarded)
        load()
    }

    // MARK: Queries

    var active: [Habit] { habits.filter { !$0.archived } }
    var archived: [Habit] { habits.filter(\.archived) }

    func habit(_ id: UUID) -> Habit? { habits.first { $0.id == id } }

    func stats(for habit: Habit) -> HabitStats { HabitStats(habit: habit, today: today) }

    func refreshToday() {
        let now = Day.today
        if now != today {
            today = now
            publishWidgetSnapshot()
        }
    }

    // MARK: Changes

    func add(_ habit: Habit) {
        habits.append(habit)
        changed(rescheduling: habit)
    }

    func update(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[i] = habit
        changed(rescheduling: habit)
    }

    func tap(_ id: UUID, on day: Day) {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        let wasComplete = habits[i].isComplete(on: day)
        habits[i].tap(on: day)
        let feedback = UINotificationFeedbackGenerator()
        if !wasComplete && habits[i].isComplete(on: day) {
            feedback.notificationOccurred(.success)
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        save()
    }

    func setCount(_ id: UUID, _ count: Int, on day: Day) {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[i].setCount(count, on: day)
        save()
    }

    func setArchived(_ id: UUID, _ archived: Bool) {
        guard var h = habit(id) else { return }
        h.archived = archived
        update(h)
    }

    func delete(_ id: UUID) {
        habits.removeAll { $0.id == id }
        NotificationScheduler.cancel(habitID: id)
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        var list = active
        list.move(fromOffsets: source, toOffset: destination)
        habits = list + archived
        save()
    }

    /// Adds starter habits chosen during onboarding.
    func addTemplates(_ templates: [Habit]) {
        for t in templates {
            var h = t
            h.id = UUID()
            h.createdAt = today
            h.log = [:]
            habits.append(h)
        }
        save()
    }

    private func changed(rescheduling habit: Habit) {
        save()
        Task { await NotificationScheduler.schedule(for: habit) }
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            habits = try JSONDecoder().decode([Habit].self, from: data)
        } catch {
            // Keep the unreadable file so nothing is lost, and start fresh.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("corrupt.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: fileURL, to: backup)
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(habits)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            print("Streakly: save failed: \(error)")
        }
        publishWidgetSnapshot()
    }

    /// Writes a summary a Home Screen widget can show. Uses the App Group if the app has
    /// one (needs a paid developer account), otherwise standard defaults.
    private func publishWidgetSnapshot() {
        let snapshot = WidgetSnapshot.make(habits: habits, today: today)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let defaults = UserDefaults(suiteName: Self.appGroup) ?? .standard
        defaults.set(data, forKey: Keys.widget)
    }

    #if DEBUG
    /// Fills the store with a few weeks of fake history for screenshots.
    func loadDemoData() {
        var demo: [Habit] = []
        for (n, t) in HabitTemplates.all.prefix(4).enumerated() {
            var h = t
            h.id = UUID()
            h.createdAt = today.adding(days: -90)
            h.log = [:]
            for back in 1...90 where (back * (n + 3)) % 7 != 0 {
                h.setCount(h.dailyTarget, on: today.adding(days: -back))
            }
            demo.append(h)
        }
        habits = demo
        save()
    }
    #endif
}
