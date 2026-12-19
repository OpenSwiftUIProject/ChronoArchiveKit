// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ChronoArchiveKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "ChronoArchiveCore",
            targets: ["ChronoArchiveCore"]
        ),
        .library(
            name: "ChronoArchiveKit",
            targets: ["ChronoArchiveKit"]
        ),
        .library(
            name: "ChronoArchiveExtension",
            targets: ["ChronoArchiveExtension"]
        ),
    ],
    targets: [
        .target(
            name: "ChronoArchiveCore"
        ),
        .target(
            name: "ChronoArchiveKit",
            dependencies: [
                "ChronoArchiveCore",
            ]
        ),
        .target(
            name: "ChronoArchiveExtensionObjC",
            publicHeadersPath: "include"
        ),
        .target(
            name: "ChronoArchiveExtension",
            dependencies: [
                "ChronoArchiveCore",
                "ChronoArchiveKit",
                "ChronoArchiveExtensionObjC",
            ]
        ),
        .testTarget(
            name: "ChronoArchiveKitTests",
            dependencies: [
                "ChronoArchiveCore",
                "ChronoArchiveKit",
                "ChronoArchiveExtension",
            ]
        ),
    ]
)
