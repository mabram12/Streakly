import SwiftUI

struct TodayView: View {
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @State private var selected: Day = .today
    @State private var showEditor = false
    @State private var showPaywall = false
    @State private var celebrate = false

    private var dueHabits: [Habit] { Overview.due(store.active, on: selected) }
    private var completion: Double { Overview.dayCompletion(habits: store.active, on: selected) ?? 0 }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    WeekStrip(selected: $selected)
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                    summary
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                if store.active.isEmpty {
                    emptyState
                } else if dueHabits.isEmpty {
                    Section {
                        Text("Nothing scheduled for this day. Enjoy the rest! 🌴")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        ForEach(dueHabits) { habit in
                            NavigationLink(value: habit.id) {
                                HabitRow(habit: habit, day: selected, streak: store.stats(for: habit).currentStreak) {
                                    let before = completion
                                    store.tap(habit.id, on: selected)
                                    if before < 1 && completion >= 1 { celebrate = true }
                                }
                            }
                            .contextMenu { menu(for: habit) }
                            .swipeActions(edge: .trailing) {
                                Button("Archive", systemImage: "archivebox") { store.setArchived(habit.id, true) }
                                    .tint(.gray)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(selected == store.today ? "Today" : selected.shortWeekday)
            .navigationDestination(for: UUID.self) { HabitDetailView(habitID: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add habit", systemImage: "plus.circle.fill", action: addTapped)
                        .font(.title3)
                }
            }
            .sheet(isPresented: $showEditor) { HabitEditorView(existing: nil) }
            .sheet(isPresented: $showPaywall) { PaywallView(reason: "Free includes \(FreeTier.maxHabits) habits. Go Pro for unlimited.") }
            .overlay { if celebrate { CelebrationView { celebrate = false } } }
            .onChange(of: store.today) { old, new in
                if selected == old { selected = new }
            }
        }
    }

    private var summary: some View {
        HStack(spacing: 20) {
            ZStack {
                ProgressRing(progress: completion, color: .orange, lineWidth: 12)
                Text("\(Int((completion * 100).rounded()))%")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .contentTransition(.numericText())
            }
            .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 6) {
                Text(selected.mediumString)
                    .font(.subheadline).foregroundStyle(.secondary)
                let done = dueHabits.filter { $0.isComplete(on: selected) }.count
                Text(dueHabits.isEmpty ? "Rest day" : "\(done) of \(dueHabits.count) done")
                    .font(.title2.weight(.bold))
                Text(motivation(done: done, total: dueHabits.count))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var emptyState: some View {
        Section {
            VStack(spacing: 12) {
                Text("🌱").font(.system(size: 56))
                Text("No habits yet").font(.headline)
                Text("Tap + to add your first habit.").foregroundStyle(.secondary)
                Button("Add a habit", action: addTapped).buttonStyle(.borderedProminent).tint(.orange)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }

    @ViewBuilder
    private func menu(for habit: Habit) -> some View {
        Button("Mark done", systemImage: "checkmark") { store.setCount(habit.id, habit.dailyTarget, on: selected) }
        Button("Clear", systemImage: "arrow.uturn.backward") { store.setCount(habit.id, 0, on: selected) }
        Button("Archive", systemImage: "archivebox") { store.setArchived(habit.id, true) }
    }

    private func addTapped() {
        if FreeTier.canAddHabit(activeCount: store.active.count, isPremium: purchases.isPro) {
            showEditor = true
        } else {
            showPaywall = true
        }
    }

    private func motivation(done: Int, total: Int) -> String {
        guard total > 0 else { return "Recharge for tomorrow." }
        switch Double(done) / Double(total) {
        case 1: return "Perfect day! 🎉"
        case 0.5...: return "Over halfway there."
        case 0.01...: return "Nice start, keep going."
        default: return "Every streak starts with one."
        }
    }
}

/// One habit in the Today list. The ring on the right is the check-in button.
struct HabitRow: View {
    let habit: Habit
    let day: Day
    let streak: Streak
    let onTap: () -> Void

    var body: some View {
        let color = HabitPalette.color(habit.colorName)
        let done = habit.isComplete(on: day)
        HStack(spacing: 14) {
            Text(habit.emoji)
                .font(.title2)
                .frame(width: 46, height: 46)
                .background(color.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.headline)
                    .strikethrough(done, color: .secondary)
                    .foregroundStyle(done ? .secondary : .primary)
                HStack(spacing: 8) {
                    if streak.value > 0 {
                        Label(streak.label, systemImage: "flame.fill")
                            .foregroundStyle(.orange)
                    }
                    if habit.dailyTarget > 1 {
                        Text("\(habit.count(on: day))/\(habit.dailyTarget)")
                    } else if streak.value == 0 {
                        Text(habit.schedule.summary)
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onTap) {
                ZStack {
                    ProgressRing(progress: habit.progress(on: day), color: color, lineWidth: 5)
                    if done {
                        Image(systemName: "checkmark")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(color)
                            .transition(.scale.combined(with: .opacity))
                    } else if habit.dailyTarget > 1 {
                        Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(color)
                    }
                }
                .frame(width: 40, height: 40)
                .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(done ? "Done. Tap to reset" : "Check in")
        }
        .padding(.vertical, 4)
        .animation(.spring(response: 0.3), value: done)
    }
}

/// Last 7 days; tap one to look at or backfill that day.
struct WeekStrip: View {
    @Environment(HabitStore.self) private var store
    @Binding var selected: Day

    var body: some View {
        HStack(spacing: 6) {
            ForEach((0..<7).reversed(), id: \.self) { back in
                let day = store.today.adding(days: -back)
                let value = Overview.dayCompletion(habits: store.active, on: day) ?? 0
                Button {
                    selected = day
                } label: {
                    VStack(spacing: 6) {
                        Text(day.shortWeekday.prefix(3))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ZStack {
                            ProgressRing(progress: value, color: .orange, lineWidth: 3.5)
                            Text("\(day.day)").font(.footnote.weight(.bold))
                        }
                        .frame(width: 34, height: 34)
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(
                        selected == day ? Color.orange.opacity(0.15) : .clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Confetti burst when every habit for the day is done.
struct CelebrationView: View {
    var onFinish: () -> Void
    @State private var burst = false
    @State private var fade = false
    @State private var pieces = (0..<40).map { _ in
        (x: CGFloat.random(in: -180...180), y: CGFloat.random(in: -420 ... -120),
         r: Double.random(in: 0...360), e: ["🎉", "🔥", "⭐️", "✨"].randomElement()!)
    }

    var body: some View {
        ZStack {
            ForEach(pieces.indices, id: \.self) { i in
                Text(pieces[i].e)
                    .font(.title)
                    .offset(x: burst ? pieces[i].x : 0, y: burst ? pieces[i].y : 200)
                    .rotationEffect(.degrees(burst ? pieces[i].r : 0))
            }
            Text("Perfect day!")
                .font(.system(.largeTitle, design: .rounded).weight(.black))
                .padding()
                .background(.ultraThinMaterial, in: Capsule())
                .scaleEffect(burst ? 1 : 0.4)
        }
        .opacity(fade ? 0 : 1)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { burst = true }
            withAnimation(.easeIn(duration: 0.5).delay(1.3)) { fade = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { onFinish() }
        }
    }
}
