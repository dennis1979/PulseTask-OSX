// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppleSiliconTelemetry",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "AppleSiliconTelemetry",
            targets: ["AppleSiliconTelemetry"]
        )
    ],
    targets: [
        .target(
            name: "AppleSiliconTelemetry",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("Metal"),
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "AppleSiliconTelemetryTests",
            dependencies: ["AppleSiliconTelemetry"]
        )
    ]
)
