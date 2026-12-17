import SwiftUI

struct RootView: View {
    @Environment(HabitStore.self) private var store

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "checkmark.circle.fill") }
            StatsView()
                .tabItem { Label("Progress", systemImage: "chart.bar.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .fullScreenCover(isPresented: Binding(get: { !store.hasOnboarded }, set: { store.hasOnboarded = !$0 })) {
            OnboardingView()
        }
    }
}
