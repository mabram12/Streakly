import SwiftUI

struct HabitDetailView: View {
    let habitID: UUID
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var showPaywall = false

    var body: some View {
        if let habit = store.habit(habitID) {
            content(habit)
        } else {
            ContentUnavailableView("Habit deleted", systemImage: "trash")
        }
    }

    private func content(_ habit: Habit) -> some View {
        let stats = store.stats(for: habit)
        let color = HabitPalette.color(habit.colorName)
        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Text(habit.emoji)
                        .font(.system(size: 52))
                        .frame(width: 96, height: 96)
                        .background(color.opacity(0.18), in: Circle())
                    Text(habit.name).font(.title.weight(.bold)).multilineTextAlignment(.center)
                    Text(subtitle(habit)).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.top)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatTile(title: "Current streak", value: stats.currentStreak.label, symbol: "flame.fill", color: .orange)
                    StatTile(title: "Best streak", value: stats.bestStreak.label, symbol: "trophy.fill", color: .yellow)
                    StatTile(title: "Last 30 days", value: "\(Int((stats.completionRate(lastDays: 30) * 100).rounded()))%", symbol: "chart.pie.fill", color: color)
                    StatTile(title: "Total check-ins", value: "\(stats.totalCompletions)", symbol: "checkmark.seal.fill", color: .green)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("History").font(.headline)
                        Spacer()
                        if !purchases.isPro {
                            Button {
                                showPaywall = true
                            } label: {
                                HStack(spacing: 4) { Text("Full year"); ProBadge() }
                            }
                            .font(.caption)
                        }
                    }
                    Heatmap(
                        habit: habit,
                        weeks: purchases.isPro ? FreeTier.proHeatmapWeeks : FreeTier.heatmapWeeks,
                        today: store.today,
                        color: color
                    )
                    Text("Tap a past day on the Today tab's week strip to fill it in.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(spacing: 10) {
                    Button {
                        store.setArchived(habit.id, !habit.archived)
                        if !habit.archived { dismiss() }
                    } label: {
                        Label(habit.archived ? "Restore habit" : "Archive habit", systemImage: "archivebox")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete habit", systemImage: "trash").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { editing = true }
        }
        .sheet(isPresented: $editing) { HabitEditorView(existing: habit) }
        .sheet(isPresented: $showPaywall) { PaywallView(reason: "See a full year of history with Streakly Pro.") }
        .confirmationDialog("Delete \(habit.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete habit and history", role: .destructive) {
                dismiss()
                store.delete(habit.id)
            }
        } message: {
            Text("This can't be undone. Archive it instead to keep the history.")
        }
    }

    private func subtitle(_ habit: Habit) -> String {
        var parts = [habit.schedule.summary]
        if habit.dailyTarget > 1 { parts.append("\(habit.dailyTarget)× a day") }
        if let r = habit.reminder {
            let date = Calendar.current.date(from: DateComponents(hour: r.hour, minute: r.minute)) ?? Date()
            parts.append("🔔 " + date.formatted(date: .omitted, time: .shortened))
        }
        return parts.joined(separator: " · ")
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(value).font(.title3.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// GitHub-style grid: one column per week, one row per weekday.
struct Heatmap: View {
    let habit: Habit
    let weeks: Int
    let today: Day
    let color: Color

    private let cell: CGFloat = 14
    private let gap: CGFloat = 3

    var body: some View {
        let cal = Calendar.current
        let weekStart = Day(cal.dateInterval(of: .weekOfYear, for: today.date())!.start)
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: gap) {
                    ForEach(0..<weeks, id: \.self) { w in
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { r in
                                let day = weekStart.adding(days: (w - (weeks - 1)) * 7 + r)
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(fill(for: day))
                                    .frame(width: cell, height: cell)
                            }
                        }
                        .id(w)
                    }
                }
            }
            .onAppear { proxy.scrollTo(weeks - 1, anchor: .trailing) }
        }
        .frame(height: cell * 7 + gap * 6)
    }

    private func fill(for day: Day) -> Color {
        if day > today { return .clear }
        if day < habit.firstDay { return Color.secondary.opacity(0.08) }
        let p = habit.progress(on: day)
        if p > 0 { return color.opacity(0.25 + 0.75 * p) }
        return habit.schedule.isDue(on: day) ? Color.secondary.opacity(0.2) : Color.secondary.opacity(0.08)
    }
}
