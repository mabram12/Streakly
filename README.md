# Streakly 🔥

A clean, fast habit tracker for iPhone, built in SwiftUI. Tap to check in, watch your streaks grow,
and get a nudge when it's time. Free to use, with a one-time **Streakly Pro** upgrade.

## Features

- **Today view:** every habit due today with a progress ring. Tap the ring to check in. Habits with a
  daily target (for example 8 glasses of water) count up one tap at a time.
- **Week strip:** see the last 7 days at a glance and tap any day to fill in a check-in you missed.
- **Flexible schedules:** every day, specific weekdays, or N times a week (streaks count in weeks).
- **Streaks:** current and best streak, 30-day completion rate and total check-ins per habit.
  Today never breaks a streak until the day is over.
- **History heatmap:** a GitHub-style grid of every day you showed up.
- **Reminders:** a local notification per habit, only on the days it's due. No account or server.
- **Progress tab:** daily completion chart and a streak leaderboard of your habits.
- **Polish:** onboarding with starter habits, haptics, a confetti "Perfect day!" moment, archive
  instead of delete, reordering, dark mode.
- **Widget-ready:** the app writes a small `WidgetSnapshot` (today's habits, progress and streaks) to
  shared defaults every time something changes, so a WidgetKit extension only has to read it.

## Making money: free vs Pro

| | Free | Pro (one-time, planned $4.99) |
|---|---|---|
| Active habits | 3 | Unlimited |
| History heatmap | 12 weeks | 52 weeks |
| Progress chart | 7 days | 7 and 30 days |
| Colors | 6 | 12 |
| CSV export | – | ✓ |

The limits live in one place, `Streakly/Core/Premium.swift` (`FreeTier`), so they're easy to tune.
Pro is a **non-consumable in-app purchase** using StoreKit 2 (`Services/PurchaseManager.swift`).
Paywalls appear when a free user hits a limit (4th habit, Pro color, 30-day chart, full-year history,
export) and from Settings.

To sell it on the App Store:

1. Join the Apple Developer Program ($99/yr) and create the app in App Store Connect.
2. Add a non-consumable in-app purchase with the product id `com.example.streakly.pro` (or change
   `PurchaseManager.proProductID` to match yours). Change the bundle id from `com.example.streakly`.
3. Test purchases in Xcode with `Config/Streakly.storekit`: Product → Scheme → Edit Scheme → Run →
   Options → StoreKit Configuration → `Streakly.storekit`.
4. Before release, change or remove the developer unlock code (below).

## Install on your iPhone with Sideloadly

Every push builds an **unsigned .ipa** on GitHub Actions (macOS runner, latest Xcode).

1. Get the .ipa, either from the repo's **Releases** page (`latest` → `Streakly-unsigned.ipa`), or from
   **Actions** → the newest green **Build** run → **Artifacts** → `Streakly-unsigned-ipa` (a zip that
   holds the .ipa).
2. Open **Sideloadly**, plug in your iPhone, drag the .ipa in, enter your Apple ID and press **Start**.
   Sideloadly signs it with your Apple ID.
3. On the phone: Settings → General → VPN & Device Management → trust your Apple ID. On iOS 16+ also
   turn on Settings → Privacy & Security → Developer Mode.

With a free Apple ID, sideloaded apps expire after 7 days. Re-sideload over the existing app to refresh it;
your habits stay as long as you don't delete the app first.

**Pro in sideloaded builds:** the App Store can't process purchases for sideloaded apps, so the buy
button explains that. To try Pro features on your own phone, go to Settings, tap **Version** 5 times
and enter `STREAKLY-DEV`. The same menu can lock Pro again.

## Build it yourself

- Xcode 16 or later, iOS 17 or later.
- Open `Streakly.xcodeproj`, choose your Team under Signing & Capabilities, and press Run.
- Logic tests (streaks, schedules, free-tier limits, CSV) run without a simulator: `swift test`.
- Debug builds have **Settings → Load demo data**, which fills 90 days of history for screenshots.

## Adding the Home Screen widget

Widgets need an App Group, which needs a paid developer account (and Sideloadly's free signing can't
keep one), so the widget target isn't included yet. When you're ready:

1. File → New → Target → **Widget Extension**.
2. Add the same App Group to the app and the widget, and set `HabitStore.appGroup` to it.
3. In the widget, read `UserDefaults(suiteName: appGroup)?.data(forKey: "streakly.widgetSnapshot")`
   and decode it as `WidgetSnapshot` (add `Streakly/Core` files to the widget target).

## Project layout

```
Streakly/
  App/        App entry point
  Core/       Plain Swift: models, streak maths, free tier, CSV, widget snapshot (unit-tested)
  State/      HabitStore: saving, loading, check-ins
  Services/   Notifications and StoreKit purchases
  Views/      SwiftUI screens
Config/       Info.plist and the StoreKit test configuration
Tests/        Unit tests for Core
```

Data is stored as JSON in the app's Application Support folder and never leaves the phone.
