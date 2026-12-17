import Foundation

public enum StreakUnit: String, Sendable {
    case days, weeks
}

public struct Streak: Equatable, Sendable {
    public var value: Int
    public var unit: StreakUnit

    public var label: String {
        switch unit {
        case .days: return value == 1 ? "1 day" : "\(value) days"
        case .weeks: return value == 1 ? "1 week" : "\(value) weeks"
        }
    }

    public var shortLabel: String {
        unit == .days ? "\(value)" : "\(value)w"
    }
}

/// One unit of "did you keep the habit": a due day, or a week for N-times-a-week habits.
struct Period {
    var satisfied: Bool
    /// The period that contains today. If it isn't satisfied yet it is still open, so it
    /// neither extends nor breaks a streak.
    var isCurrent: Bool
}

public struct HabitStats: Sendable {
    public let habit: Habit
    public let today: Day
    public let calendar: Calendar

    /// Stats never look further back than this, to keep them fast on old habits.
    public static let maxHistoryDays = 3 * 366

    public init(habit: Habit, today: Day, calendar: Calendar = .current) {
        self.habit = habit
        self.today = today
        self.calendar = calendar
    }

    var startDay: Day {
        let floor = today.adding(days: -Self.maxHistoryDays, calendar: calendar)
        return max(habit.firstDay, floor)
    }

    func periods() -> [Period] {
        let days = Day.range(from: startDay, through: today, calendar: calendar)
        switch habit.schedule {
        case .daily, .weekdays:
            return days
                .filter { habit.schedule.isDue(on: $0, calendar: calendar) }
                .map { Period(satisfied: habit.isComplete(on: $0), isCurrent: $0 == today) }
        case .timesPerWeek(let target):
            var weeks: [(start: Date, done: Int)] = []
            for d in days {
                let start = calendar.dateInterval(of: .weekOfYear, for: d.date(in: calendar))!.start
                let done = habit.isComplete(on: d) ? 1 : 0
                if let last = weeks.last, last.start == start {
                    weeks[weeks.count - 1].done += done
                } else {
                    weeks.append((start, done))
                }
            }
            return weeks.enumerated().map { i, w in
                Period(satisfied: w.done >= target, isCurrent: i == weeks.count - 1)
            }
        }
    }

    var unit: StreakUnit {
        if case .timesPerWeek = habit.schedule { return .weeks }
        return .days
    }

    public var currentStreak: Streak {
        var count = 0
        for p in periods().reversed() {
            if p.satisfied {
                count += 1
            } else if p.isCurrent {
                continue
            } else {
                break
            }
        }
        return Streak(value: count, unit: unit)
    }

    public var bestStreak: Streak {
        var best = 0
        var run = 0
        for p in periods() {
            if p.satisfied {
                run += 1
                best = max(best, run)
            } else if !p.isCurrent {
                run = 0
            }
        }
        return Streak(value: best, unit: unit)
    }

    /// Share of due days completed in the last `days` days (today only counts if done).
    /// For N-times-a-week habits it is completions against N per 7 days.
    public func completionRate(lastDays days: Int) -> Double {
        let from = max(startDay, today.adding(days: -(days - 1), calendar: calendar))
        let span = Day.range(from: from, through: today, calendar: calendar)
        if case .timesPerWeek(let n) = habit.schedule {
            let done = span.filter { habit.isComplete(on: $0) }.count
            let expected = max(1, Int((Double(span.count) / 7 * Double(n)).rounded(.up)))
            return min(1, Double(done) / Double(expected))
        }
        var due = 0
        var done = 0
        for d in span where habit.schedule.isDue(on: d, calendar: calendar) {
            let complete = habit.isComplete(on: d)
            if d == today && !complete { continue }
            due += 1
            if complete { done += 1 }
        }
        return due == 0 ? 0 : Double(done) / Double(due)
    }

    /// Total number of days the habit was completed.
    public var totalCompletions: Int {
        habit.log.compactMap { key, count in
            count >= habit.dailyTarget ? Day(key: key) : nil
        }.count
    }
}

public enum Overview {
    /// Share of habits due on `day` that are complete. Returns nil when nothing was due.
    public static func dayCompletion(habits: [Habit], on day: Day, calendar: Calendar = .current) -> Double? {
        let due = habits.filter { !$0.archived && $0.createdAt <= day && $0.schedule.isDue(on: day, calendar: calendar) }
        guard !due.isEmpty else { return nil }
        let total = due.reduce(0.0) { $0 + $1.progress(on: day) }
        return total / Double(due.count)
    }

    /// Habits to show on a given day: active, created by then, and due that day.
    public static func due(_ habits: [Habit], on day: Day, calendar: Calendar = .current) -> [Habit] {
        habits.filter { !$0.archived && $0.createdAt <= day && $0.schedule.isDue(on: day, calendar: calendar) }
    }
}
