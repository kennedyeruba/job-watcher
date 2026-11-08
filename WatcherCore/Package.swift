// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "WatcherCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "WatcherCore", targets: ["WatcherCore"]),
    ],
    targets: [
        .target(name: "WatcherCore"),
        .testTarget(
            name: "WatcherCoreTests",
            dependencies: ["WatcherCore"],
            // Recorded Source responses are read from disk by path, not bundled.
            exclude: ["Fixtures"]
        ),
    ]
)
