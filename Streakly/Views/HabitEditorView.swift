import SwiftUI

/// Create a habit, or edit one when `existing` is set.
struct HabitEditorView: View {
    let existing: Habit?
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var emoji = "✅"
    @State private var colorName = "orange"
    @State private var kind = Kind.daily
    @State private var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    @State private var perWeek = 3
    @State private var target = 1
    @State private var remind = false
    @State private var reminderTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? Date()
    @State private var showPaywall = false
    @State private var loaded = false

    enum Kind: String, CaseIterable, Identifiable {
        case daily = "Every day"
        case weekdays = "Some days"
        case perWeek = "Per week"
        var id: String { rawValue }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(emoji)
                            .font(.title)
                            .frame(width: 52, height: 52)
                            .background(HabitPalette.color(colorName).opacity(0.2), in: Circle())
                        TextField("Habit name", text: $name)
                            .font(.title3)
                            .submitLabel(.done)
                    }
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                        ForEach(EmojiChoices.all, id: \.self) { e in
                            Text(e)
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .background(e == emoji ? HabitPalette.color(colorName).opacity(0.25) : .clear, in: Circle())
                                .onTapGesture { emoji = e }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(HabitPalette.all) { item in
                            let locked = HabitPalette.isPro(item.name) && !purchases.isPro
                            ZStack {
                                Circle().fill(item.color).frame(width: 34, height: 34)
                                if colorName == item.name {
                                    Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(.white)
                                } else if locked {
                                    Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.white.opacity(0.9))
                                }
                            }
                            .onTapGesture {
                                if locked { showPaywall = true } else { colorName = item.name }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Color")
                } footer: {
                    if !purchases.isPro { Text("The second row comes with Streakly Pro.") }
                }

                Section("Schedule") {
                    Picker("Repeat", selection: $kind) {
                        ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch kind {
                    case .daily:
                        EmptyView()
                    case .weekdays:
                        WeekdayPicker(selection: $weekdays)
                    case .perWeek:
                        Stepper("\(perWeek)× a week", value: $perWeek, in: 1...6)
                    }

                    Stepper(target == 1 ? "Once a day" : "\(target)× a day", value: $target, in: 1...30)
                }

                Section {
                    Toggle("Daily reminder", isOn: $remind.animation())
                    if remind {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Reminder")
                } footer: {
                    if remind && kind == .weekdays {
                        Text("You'll be reminded only on the days you picked.")
                    }
                }
            }
            .navigationTitle(existing == nil ? "New habit" : "Edit habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty || (kind == .weekdays && weekdays.isEmpty))
                }
            }
            .sheet(isPresented: $showPaywall) { PaywallView(reason: "Unlock every color with Streakly Pro.") }
            .onAppear(perform: load)
        }
    }

    private var schedule: HabitSchedule {
        switch kind {
        case .daily: return .daily
        case .weekdays: return weekdays.count == 7 ? .daily : .weekdays(weekdays)
        case .perWeek: return .timesPerWeek(perWeek)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let h = existing else { return }
        name = h.name
        emoji = h.emoji
        colorName = h.colorName
        target = h.dailyTarget
        switch h.schedule {
        case .daily: kind = .daily
        case .weekdays(let days): kind = .weekdays; weekdays = days
        case .timesPerWeek(let n): kind = .perWeek; perWeek = n
        }
        if let r = h.reminder {
            remind = true
            reminderTime = Calendar.current.date(from: DateComponents(hour: r.hour, minute: r.minute)) ?? reminderTime
        }
    }

    private func save() {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let reminder = remind ? ReminderTime(hour: parts.hour ?? 9, minute: parts.minute ?? 0) : nil
        if var h = existing {
            h.name = trimmedName
            h.emoji = emoji
            h.colorName = colorName
            h.schedule = schedule
            h.dailyTarget = target
            h.reminder = reminder
            store.update(h)
        } else {
            store.add(Habit(
                name: trimmedName, emoji: emoji, colorName: colorName, schedule: schedule,
                dailyTarget: target, reminder: reminder, createdAt: store.today
            ))
        }
        dismiss()
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        // Start the row on the user's first weekday.
        let first = Calendar.current.firstWeekday
        let order = (0..<7).map { (first - 1 + $0) % 7 + 1 }
        HStack {
            ForEach(order, id: \.self) { d in
                let on = selection.contains(d)
                Text(symbols[d - 1])
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(on ? Color.orange : Color.secondary.opacity(0.15), in: Circle())
                    .foregroundStyle(on ? .white : .primary)
                    .onTapGesture {
                        if on { selection.remove(d) } else { selection.insert(d) }
                    }
            }
        }
    }
}
