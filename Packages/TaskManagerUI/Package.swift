// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TaskManagerUI",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "TaskManagerUI",
            targets: ["TaskManagerUI"]
        )
    ],
    dependencies: [
        .package(path: "../AppleSiliconTelemetry")
    ],
    targets: [
        .target(
            name: "TaskManagerUI",
            dependencies: [
                .product(name: "AppleSiliconTelemetry", package: "AppleSiliconTelemetry")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon")
            ]
        ),
        .testTarget(
            name: "TaskManagerUITests",
            dependencies: ["TaskManagerUI"]
        )
    ]
)
