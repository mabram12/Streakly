import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @Environment(\.openURL) private var openURL
    @State private var showPaywall = false
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var versionTaps = 0
    @State private var showUnlock = false
    @State private var unlockCode = ""
    @State private var unlockResult: String?

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if purchases.isPro {
                        Label {
                            VStack(alignment: .leading) {
                                Text("Streakly Pro").font(.headline)
                                Text("All features unlocked").font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                        }
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            HStack {
                                Text("🔥").font(.largeTitle)
                                VStack(alignment: .leading) {
                                    HStack { Text("Upgrade to Pro").font(.headline); ProBadge() }
                                    Text("Unlimited habits, full history and more").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                        Button("Restore purchase") { Task { await purchases.restore() } }
                    }
                }

                Section("Reminders") {
                    switch notificationStatus {
                    case .denied:
                        Button("Turn on notifications in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    case .notDetermined:
                        Button("Allow reminders") {
                            Task {
                                _ = await NotificationScheduler.requestAuthorization()
                                await refreshStatus()
                                await NotificationScheduler.rescheduleAll(store.active)
                            }
                        }
                    default:
                        Label("Notifications are on", systemImage: "bell.badge.fill")
                    }
                    Text("Set a reminder time for each habit when you edit it.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("Habits") {
                    NavigationLink("Reorder habits") { ReorderView() }
                    NavigationLink {
                        ArchivedView()
                    } label: {
                        LabeledContent("Archived", value: "\(store.archived.count)")
                    }
                    if purchases.isPro {
                        ShareLink(item: csvFile(), preview: SharePreview("Streakly export")) {
                            Label("Export CSV", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            HStack { Label("Export CSV", systemImage: "square.and.arrow.up"); Spacer(); ProBadge() }
                        }
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: version)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            versionTaps += 1
                            if versionTaps >= 5 {
                                versionTaps = 0
                                showUnlock = true
                            }
                        }
                    Text("Your habits stay on this phone. Streakly has no account and no tracking.")
                        .font(.caption).foregroundStyle(.secondary)
                    #if DEBUG
                    Button("Load demo data") { store.loadDemoData() }
                    #endif
                }
            }
            .navigationTitle("Settings")
            .task { await refreshStatus() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .alert("Developer unlock", isPresented: $showUnlock) {
                TextField("Code", text: $unlockCode)
                    .textInputAutocapitalization(.characters)
                Button("Unlock") {
                    unlockResult = purchases.developerUnlock(code: unlockCode) ? "Pro unlocked on this phone." : "That code didn't work."
                    unlockCode = ""
                }
                if purchases.isDeveloperUnlocked {
                    Button("Lock Pro again", role: .destructive) { purchases.developerLock() }
                }
                Button("Cancel", role: .cancel) { unlockCode = "" }
            } message: {
                Text("For testing sideloaded builds that can't reach the App Store.")
            }
            .alert(unlockResult ?? "", isPresented: Binding(get: { unlockResult != nil }, set: { if !$0 { unlockResult = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func refreshStatus() async {
        notificationStatus = await NotificationScheduler.authorizationStatus()
    }

    private func csvFile() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Streakly.csv")
        try? CSVExporter.export(store.habits).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

struct ReorderView: View {
    @Environment(HabitStore.self) private var store

    var body: some View {
        List {
            ForEach(store.active) { h in
                Label { Text(h.name) } icon: { Text(h.emoji) }
            }
            .onMove { store.move(from: $0, to: $1) }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Reorder")
    }
}

struct ArchivedView: View {
    @Environment(HabitStore.self) private var store
    @Environment(PurchaseManager.self) private var purchases
    @State private var showPaywall = false

    var body: some View {
        List {
            if store.archived.isEmpty {
                Text("Archived habits keep their history but leave your Today list.")
                    .foregroundStyle(.secondary)
            }
            ForEach(store.archived) { h in
                HStack {
                    Text(h.emoji)
                    Text(h.name)
                    Spacer()
                    Button("Restore") {
                        if FreeTier.canAddHabit(activeCount: store.active.count, isPremium: purchases.isPro) {
                            store.setArchived(h.id, false)
                        } else {
                            showPaywall = true
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { store.delete(h.id) }
                }
            }
        }
        .navigationTitle("Archived")
        .sheet(isPresented: $showPaywall) { PaywallView(reason: "Free includes \(FreeTier.maxHabits) active habits.") }
    }
}
