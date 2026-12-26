// swift-tools-version: 6.1

import Foundation
import PackageDescription

#if canImport(Darwin)
let localOpenSwiftUIPath = Context.environment["CHRONOARCHIVEKIT_OPENSWIFTUI_PATH"].flatMap {
    $0.isEmpty ? nil : $0
}

let packageDependencies: [Package.Dependency]
let openSwiftUITargetDependencies: [Target.Dependency]
let supportedPlatforms: [SupportedPlatform]

if let localOpenSwiftUIPath {
    let openSwiftUIURL = URL(fileURLWithPath: localOpenSwiftUIPath).standardizedFileURL
    let openSwiftUIPackageName = openSwiftUIURL.lastPathComponent
    let localPrivateFrameworksPath = Context.environment["CHRONOARCHIVEKIT_PRIVATE_FRAMEWORKS_PATH"]
        ?? openSwiftUIURL.deletingLastPathComponent().appendingPathComponent("DarwinPrivateFrameworks").path
    let privateFrameworksPackageName = URL(fileURLWithPath: localPrivateFrameworksPath).standardizedFileURL.lastPathComponent

    packageDependencies = [
        .package(path: localOpenSwiftUIPath),
        .package(path: localPrivateFrameworksPath),
    ]
    openSwiftUITargetDependencies = [
        .product(name: "OpenSwiftUI", package: openSwiftUIPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "AttributeGraph", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "RenderBox", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "CoreUI", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "CoreMaterial", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "CoreSVG", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "SFSymbols", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "Symbols", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
        .product(name: "FeatureFlags", package: privateFrameworksPackageName, condition: .when(traits: ["OpenSwiftUI"])),
    ]
    supportedPlatforms = [
        .iOS(.v18),
        .macOS(.v15),
        .visionOS(.v2),
    ]
} else {
    packageDependencies = [
        .package(
            url: "https://github.com/OpenSwiftUIProject/OpenSwiftUI-spm.git",
            from: "0.28.0"
        ),
    ]
    openSwiftUITargetDependencies = [
        .product(
            name: "OpenSwiftUI",
            package: "OpenSwiftUI-spm",
            condition: .when(traits: ["OpenSwiftUI"])
        ),
    ]
    supportedPlatforms = [
        .iOS(.v17),
        .macOS(.v14),
        .visionOS(.v1),
    ]
}

let openSwiftUITraitSwiftSettings: [SwiftSetting] = [
    .define("CHRONOARCHIVEKIT_OPENSWIFTUI", .when(traits: ["OpenSwiftUI"])),
]

let packageProducts: [Product] = [
    .library(
        name: "ChronoArchiveCore",
        targets: ["ChronoArchiveCore"]
    ),
    .library(
        name: "ChronoArchiveKit",
        targets: ["ChronoArchiveKit"]
    ),
    .library(
        name: "ChronoArchiveSamples",
        targets: ["ChronoArchiveSamples"]
    ),
    .library(
        name: "ChronoArchiveExtension",
        targets: ["ChronoArchiveExtension"]
    ),
]

let packageTraits: Set<Trait> = [
    .trait(
        name: "OpenSwiftUI",
        description: "Enable 1:1 .chrono-timeline archive playback and DisplayList decoding verification via OpenSwiftUI."
    ),
]

let packageTargets: [Target] = [
    .target(
        name: "ChronoArchiveCore"
    ),
    .target(
        name: "ChronoArchiveKit",
        dependencies: [
            "ChronoArchiveCore",
        ] + openSwiftUITargetDependencies,
        swiftSettings: openSwiftUITraitSwiftSettings
    ),
    .target(
        name: "ChronoArchiveSamples",
        dependencies: [
            "ChronoArchiveKit",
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
            "ChronoArchiveSamples",
            "ChronoArchiveExtension",
        ] + openSwiftUITargetDependencies,
        swiftSettings: openSwiftUITraitSwiftSettings
    ),
]
#else
let supportedPlatforms: [SupportedPlatform] = [
    .iOS(.v17),
    .macOS(.v14),
    .visionOS(.v1),
]
let packageDependencies: [Package.Dependency] = []
let packageProducts: [Product] = [
    .library(
        name: "ChronoArchiveCore",
        targets: ["ChronoArchiveCore"]
    ),
]
let packageTraits: Set<Trait> = []
let packageTargets: [Target] = [
    .target(
        name: "ChronoArchiveCore"
    ),
    .testTarget(
        name: "ChronoArchiveKitTests",
        dependencies: [
            "ChronoArchiveCore",
        ]
    ),
]
#endif

let package = Package(
    name: "ChronoArchiveKit",
    platforms: supportedPlatforms,
    products: packageProducts,
    traits: packageTraits,
    dependencies: packageDependencies,
    targets: packageTargets
)
