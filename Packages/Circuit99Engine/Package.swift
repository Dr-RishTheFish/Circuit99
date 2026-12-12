// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Circuit99Engine",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "Circuit99Engine",
            targets: ["Circuit99Engine"]
        )
    ],
    targets: [
        .target(
            name: "Circuit99Engine",
            path: "Sources/Circuit99Engine",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency")
            ]
        ),
        .testTarget(
            name: "Circuit99EngineTests",
            dependencies: ["Circuit99Engine"],
            path: "Tests/Circuit99EngineTests"
        )
    ]
)
