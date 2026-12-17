import Foundation

/// A calendar day with no time or time zone attached. Stored as "yyyy-MM-dd".
public struct Day: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public init?(key: String) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public var key: String { String(format: "%04d-%02d-%02d", year, month, day) }
    public var description: String { key }

    /// Noon on this day, which avoids daylight-saving edge cases when doing date maths.
    public func date(in calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    public func adding(days: Int, calendar: Calendar = .current) -> Day {
        Day(calendar.date(byAdding: .day, value: days, to: date(in: calendar))!, calendar: calendar)
    }

    /// 1 = Sunday … 7 = Saturday, matching `Calendar.component(.weekday, …)`.
    public func weekday(calendar: Calendar = .current) -> Int {
        calendar.component(.weekday, from: date(in: calendar))
    }

    public static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(key)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let raw = try c.decode(String.self)
        guard let d = Day(key: raw) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad day \(raw)")
        }
        self = d
    }

    /// Inclusive range of days from `start` to `end`.
    public static func range(from start: Day, through end: Day, calendar: Calendar = .current) -> [Day] {
        guard start <= end else { return [] }
        var out: [Day] = []
        var d = start
        while d <= end {
            out.append(d)
            d = d.adding(days: 1, calendar: calendar)
        }
        return out
    }
}

/// How often a habit should be done.
public enum HabitSchedule: Codable, Hashable, Sendable {
    /// Every day.
    case daily
    /// Only on these weekdays (1 = Sunday … 7 = Saturday).
    case weekdays(Set<Int>)
    /// Any days, as long as it happens this many times in a week.
    case timesPerWeek(Int)

    public func isDue(on day: Day, calendar: Calendar = .current) -> Bool {
        switch self {
        case .daily, .timesPerWeek: return true
        case .weekdays(let days): return days.contains(day.weekday(calendar: calendar))
        }
    }

    public var summary: String {
        switch self {
        case .daily:
            return "Every day"
        case .weekdays(let days):
            if days == [2, 3, 4, 5, 6] { return "Weekdays" }
            if days == [1, 7] { return "Weekends" }
            if days.count == 7 { return "Every day" }
            let symbols = Calendar(identifier: .gregorian).shortWeekdaySymbols
            return days.sorted().map { symbols[$0 - 1] }.joined(separator: ", ")
        case .timesPerWeek(let n):
            return n == 1 ? "Once a week" : "\(n)× a week"
        }
    }
}

public struct ReminderTime: Codable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int
    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }
}

public struct Habit: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    /// Name of a colour in the app's palette.
    public var colorName: String
    public var schedule: HabitSchedule
    /// How many times per day counts as done (e.g. 8 glasses of water).
    public var dailyTarget: Int
    public var reminder: ReminderTime?
    public var createdAt: Day
    public var archived: Bool
    /// Day key ("yyyy-MM-dd") → how many times it was done that day.
    public var log: [String: Int]

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "✅",
        colorName: String = "orange",
        schedule: HabitSchedule = .daily,
        dailyTarget: Int = 1,
        reminder: ReminderTime? = nil,
        createdAt: Day = Day(Date()),
        archived: Bool = false,
        log: [String: Int] = [:]
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorName = colorName
        self.schedule = schedule
        self.dailyTarget = max(1, dailyTarget)
        self.reminder = reminder
        self.createdAt = createdAt
        self.archived = archived
        self.log = log
    }

    public func count(on day: Day) -> Int { log[day.key] ?? 0 }

    public func isComplete(on day: Day) -> Bool { count(on: day) >= dailyTarget }

    public func progress(on day: Day) -> Double {
        min(1, Double(count(on: day)) / Double(dailyTarget))
    }

    /// Adds one check-in; once the target is reached another tap resets the day to zero.
    public mutating func tap(on day: Day) {
        let c = count(on: day)
        setCount(c >= dailyTarget ? 0 : c + 1, on: day)
    }

    public mutating func setCount(_ value: Int, on day: Day) {
        let v = max(0, value)
        if v == 0 { log.removeValue(forKey: day.key) } else { log[day.key] = v }
    }

    /// First day that matters for stats: creation day, or an earlier logged day.
    public var firstDay: Day {
        let earliest = log.keys.compactMap(Day.init(key:)).min()
        if let e = earliest, e < createdAt { return e }
        return createdAt
    }
}
