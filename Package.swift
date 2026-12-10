// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ATR",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ATR",
            path: "Sources/ATR",
            resources: []
        )
    ]
)
