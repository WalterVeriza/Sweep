// swift-tools-version: 5.9
// Sweep — created by Walter Veriza (walterveriza) © 2026
import PackageDescription

let package = Package(
    name: "Sweep",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Sweep",
            path: "Sources/Sweep"
        )
    ]
)
