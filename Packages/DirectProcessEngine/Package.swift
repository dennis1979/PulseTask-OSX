// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DirectProcessEngine",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "DirectProcessEngine",
            targets: ["DirectProcessEngine"]
        )
    ],
    dependencies: [
        .package(path: "../AppleSiliconTelemetry")
    ],
    targets: [
        .target(
            name: "DirectProcessEngine",
            dependencies: [
                .product(name: "AppleSiliconTelemetry", package: "AppleSiliconTelemetry")
            ],
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "DirectProcessEngineTests",
            dependencies: ["DirectProcessEngine"]
        )
    ]
)
