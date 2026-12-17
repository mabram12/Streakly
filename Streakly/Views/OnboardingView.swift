import SwiftUI

/// First launch: a short welcome, then pick up to three starter habits.
struct OnboardingView: View {
    @Environment(HabitStore.self) private var store
    @State private var picked: Set<String> = ["Drink water", "Read 10 pages"]
    @State private var page = 0

    var body: some View {
        NavigationStack {
            Group {
                if page == 0 { welcome } else { chooser }
            }
            .animation(.easeInOut, value: page)
        }
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("🔥").font(.system(size: 96))
            Text("Streakly")
                .font(.system(size: 44, weight: .black, design: .rounded))
            Text("Build habits that stick, one day at a time. Tap to check in, watch your streaks grow.")
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)
            Spacer()
            Button {
                page = 1
            } label: {
                Text("Get started").font(.headline).frame(maxWidth: .infinity).padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    private var chooser: some View {
        List {
            Section {
                ForEach(HabitTemplates.all, id: \.name) { t in
                    Button {
                        toggle(t.name)
                    } label: {
                        HStack(spacing: 14) {
                            Text(t.emoji)
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .background(HabitPalette.color(t.colorName).opacity(0.2), in: Circle())
                            VStack(alignment: .leading) {
                                Text(t.name).foregroundStyle(.primary)
                                Text(t.dailyTarget > 1 ? "\(t.dailyTarget)× a day" : t.schedule.summary)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: picked.contains(t.name) ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(picked.contains(t.name) ? .orange : .secondary)
                        }
                    }
                }
            } header: {
                Text("Pick up to \(FreeTier.maxHabits) to start. You can add your own later.")
            }
        }
        .navigationTitle("Choose habits")
        .safeAreaInset(edge: .bottom) {
            Button {
                store.addTemplates(HabitTemplates.all.filter { picked.contains($0.name) })
                store.hasOnboarded = true
            } label: {
                Text(picked.isEmpty ? "Skip for now" : "Start with \(picked.count)")
                    .font(.headline).frame(maxWidth: .infinity).padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .padding()
            .background(.bar)
        }
    }

    private func toggle(_ name: String) {
        if picked.contains(name) {
            picked.remove(name)
        } else if picked.count < FreeTier.maxHabits {
            picked.insert(name)
        }
    }
}
