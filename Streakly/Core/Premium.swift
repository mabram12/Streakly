import Foundation

/// What the free tier includes and what Streakly Pro unlocks.
public enum PremiumFeature: String, CaseIterable, Identifiable, Sendable {
    case unlimitedHabits
    case fullHistory
    case allColors
    case csvExport

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .unlimitedHabits: return "Unlimited habits"
        case .fullHistory: return "A full year of history"
        case .allColors: return "Every color and icon"
        case .csvExport: return "Export to CSV"
        }
    }

    public var detail: String {
        switch self {
        case .unlimitedHabits: return "Track as many habits as you like. Free covers \(FreeTier.maxHabits)."
        case .fullHistory: return "52-week heatmaps and 30-day trends, not just the last \(FreeTier.heatmapWeeks) weeks."
        case .allColors: return "Unlock \(FreeTier.proColorCount) extra colors for your habits."
        case .csvExport: return "Take your data to a spreadsheet any time."
        }
    }

    public var symbol: String {
        switch self {
        case .unlimitedHabits: return "infinity"
        case .fullHistory: return "calendar"
        case .allColors: return "paintpalette.fill"
        case .csvExport: return "square.and.arrow.up"
        }
    }
}

public enum FreeTier {
    public static let maxHabits = 3
    public static let heatmapWeeks = 12
    public static let proHeatmapWeeks = 52
    public static let proColorCount = 6

    public static func canAddHabit(activeCount: Int, isPremium: Bool) -> Bool {
        isPremium || activeCount < maxHabits
    }
}

/// Small, codable summary of today that a Home Screen widget can read.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var name: String
        public var emoji: String
        public var colorName: String
        public var progress: Double
        public var streak: Int
    }

    public var day: Day
    public var completion: Double
    public var items: [Item]

    public static func make(habits: [Habit], today: Day, calendar: Calendar = .current) -> WidgetSnapshot {
        let due = Overview.due(habits, on: today, calendar: calendar)
        return WidgetSnapshot(
            day: today,
            completion: Overview.dayCompletion(habits: habits, on: today, calendar: calendar) ?? 0,
            items: due.map {
                Item(
                    name: $0.name, emoji: $0.emoji, colorName: $0.colorName,
                    progress: $0.progress(on: today),
                    streak: HabitStats(habit: $0, today: today, calendar: calendar).currentStreak.value
                )
            }
        )
    }
}

public enum CSVExporter {
    /// One row per habit per logged day: date,habit,count,target,completed
    public static func export(_ habits: [Habit]) -> String {
        var lines = ["date,habit,count,target,completed"]
        for h in habits.sorted(by: { $0.name < $1.name }) {
            for key in h.log.keys.sorted() {
                let count = h.log[key] ?? 0
                lines.append("\(key),\(escape(h.name)),\(count),\(h.dailyTarget),\(count >= h.dailyTarget)")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func escape(_ s: String) -> String {
        guard s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

/// Starter habits offered on first launch.
public enum HabitTemplates {
    public static let all: [Habit] = [
        Habit(name: "Drink water", emoji: "💧", colorName: "blue", dailyTarget: 8),
        Habit(name: "Read 10 pages", emoji: "📚", colorName: "purple"),
        Habit(name: "Walk 8,000 steps", emoji: "🚶", colorName: "green"),
        Habit(name: "Meditate", emoji: "🧘", colorName: "teal"),
        Habit(name: "Work out", emoji: "💪", colorName: "red", schedule: .timesPerWeek(3)),
        Habit(name: "No phone in bed", emoji: "📵", colorName: "purple"),
        Habit(name: "Journal", emoji: "✍️", colorName: "orange", schedule: .weekdays([2, 3, 4, 5, 6])),
        Habit(name: "Floss", emoji: "🦷", colorName: "red"),
    ]
}
