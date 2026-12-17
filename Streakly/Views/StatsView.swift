import Charts
import SwiftUI

struct StatsView: View {
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @State private var range = 7
    @State private var showPaywall = false

    private struct Point: Identifiable {
        let day: Day
        let value: Double
        var id: String { day.key }
    }

    private var points: [Point] {
        (0..<range).reversed().map { back in
            let d = store.today.adding(days: -back)
            return Point(day: d, value: (Overview.dayCompletion(habits: store.active, on: d) ?? 0) * 100)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if store.active.isEmpty {
                    ContentUnavailableView("No data yet", systemImage: "chart.bar", description: Text("Add a habit and check in to see your progress."))
                } else {
                    Section {
                        Picker("Range", selection: $range) {
                            Text("7 days").tag(7)
                            Text("30 days").tag(30)
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: range) { _, new in
                            if new == 30 && !purchases.isPro {
                                range = 7
                                showPaywall = true
                            }
                        }

                        Chart(points) { p in
                            BarMark(
                                x: .value("Day", p.day.date(), unit: .day),
                                y: .value("Done", p.value)
                            )
                            .foregroundStyle(p.value >= 100 ? Color.orange : Color.orange.opacity(0.45))
                            .cornerRadius(4)
                        }
                        .chartYScale(domain: 0...100)
                        .chartYAxis {
                            AxisMarks(values: [0, 50, 100]) { v in
                                AxisGridLine()
                                AxisValueLabel { Text("\(Int(v.as(Double.self) ?? 0))%") }
                            }
                        }
                        .chartXAxis {
                            AxisMarks(values: .stride(by: .day, count: range == 7 ? 1 : 7)) { _ in
                                AxisValueLabel(format: .dateTime.weekday(.narrow))
                            }
                        }
                        .frame(height: 180)
                        .padding(.vertical, 8)

                        let perfect = points.filter { $0.value >= 100 }.count
                        LabeledContent("Perfect days", value: "\(perfect) of \(range)")
                        let average = Int((points.reduce(0.0) { $0 + $1.value } / Double(max(1, points.count))).rounded())
                        LabeledContent("Average", value: "\(average)%")
                    } header: {
                        HStack {
                            Text("Daily completion")
                            if !purchases.isPro { Spacer(); ProBadge().opacity(range == 30 ? 1 : 0.6) }
                        }
                    }

                    Section("Streaks") {
                        ForEach(store.active.sorted { store.stats(for: $0).currentStreak.value > store.stats(for: $1).currentStreak.value }) { habit in
                            let stats = store.stats(for: habit)
                            NavigationLink(value: habit.id) {
                                HStack {
                                    Text(habit.emoji)
                                    Text(habit.name).lineLimit(1)
                                    Spacer()
                                    VStack(alignment: .trailing) {
                                        Label(stats.currentStreak.label, systemImage: "flame.fill")
                                            .foregroundStyle(.orange)
                                            .font(.subheadline.weight(.semibold))
                                        Text("Best \(stats.bestStreak.label)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Progress")
            .navigationDestination(for: UUID.self) { HabitDetailView(habitID: $0) }
            .sheet(isPresented: $showPaywall) { PaywallView(reason: "30-day trends are part of Streakly Pro.") }
        }
    }
}
