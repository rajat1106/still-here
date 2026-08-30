// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StillHere",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "StillHere",
            path: "Sources/StillHere",
            swiftSettings: [
                // Screenshot tooling lives under Sources/StillHere/Debug and is
                // compiled only here. The Xcode target excludes it entirely.
                .define("STILLHERE_SHOTS", .when(configuration: .debug))
            ]
        )
    ]
)
