import SwiftUI

/// Habit colours. The first group is free; the rest need Streakly Pro.
struct PaletteColor: Identifiable {
    let name: String
    let color: Color
    var id: String { name }
    init(_ name: String, _ color: Color) {
        self.name = name
        self.color = color
    }
}

enum HabitPalette {
    static let free: [PaletteColor] = [
        PaletteColor("orange", .orange),
        PaletteColor("red", .red),
        PaletteColor("green", .green),
        PaletteColor("blue", .blue),
        PaletteColor("purple", .purple),
        PaletteColor("teal", .teal),
    ]

    static let pro: [PaletteColor] = [
        PaletteColor("pink", .pink),
        PaletteColor("indigo", .indigo),
        PaletteColor("mint", .mint),
        PaletteColor("yellow", .yellow),
        PaletteColor("brown", .brown),
        PaletteColor("graphite", Color(red: 0.36, green: 0.39, blue: 0.45)),
    ]

    static var all: [PaletteColor] { free + pro }

    static func color(_ name: String) -> Color {
        all.first { $0.name == name }?.color ?? .orange
    }

    static func isPro(_ name: String) -> Bool {
        pro.contains { $0.name == name }
    }
}

enum EmojiChoices {
    static let all: [String] = [
        "✅", "💧", "📚", "🚶", "🏃", "🧘", "💪", "🥗", "🍎", "😴",
        "📵", "✍️", "🎸", "🎨", "💊", "🦷", "🧹", "💰", "🌱", "☀️",
        "🧠", "🗣️", "🙏", "🚭", "🍷", "☕️", "🐶", "📞", "💻", "🚴",
    ]
}

/// Circular progress ring used for today's total and each habit.
struct ProgressRing: View {
    var progress: Double
    var color: Color
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.0001, progress))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
        }
    }
}

struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.caption2.weight(.heavy))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                LinearGradient(colors: [.orange, .pink], startPoint: .leading, endPoint: .trailing),
                in: Capsule()
            )
            .foregroundStyle(.white)
    }
}

extension Day {
    static var today: Day { Day(Date()) }

    var shortWeekday: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f.string(from: date())
    }

    var mediumString: String {
        date().formatted(.dateTime.weekday(.wide).month(.wide).day())
    }
}
