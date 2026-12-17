import SwiftUI

@main
struct StreaklyApp: App {
    @State private var store = HabitStore()
    @State private var purchases = PurchaseManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(purchases)
                .task { await purchases.start() }
                .onChange(of: scenePhase) { _, phase in
                    // Midnight may have passed while the app was in the background.
                    if phase == .active { store.refreshToday() }
                }
        }
    }
}
