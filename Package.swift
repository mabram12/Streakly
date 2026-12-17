// swift-tools-version:5.9
// Builds only the platform-independent habit/streak logic so it can be unit-tested
// with `swift test`. The iPhone app itself is built from Streakly.xcodeproj.
import PackageDescription

let package = Package(
    name: "StreaklyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "StreaklyCore", path: "Streakly/Core"),
        .testTarget(name: "StreaklyCoreTests", dependencies: ["StreaklyCore"], path: "Tests/StreaklyCoreTests"),
    ]
)
