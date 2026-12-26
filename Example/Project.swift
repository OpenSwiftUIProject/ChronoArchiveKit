import ProjectDescription

let appBundleID = "org.openswiftuiproject.openswiftui.chronoarchivekit.example"
let widgetBundleID = "org.openswiftuiproject.openswiftui.chronoarchivekit.example.widget"

let project = Project(
    name: "ChronoArchiveKitExample",
    options: .options(
        automaticSchemesOptions: .enabled()
    ),
    packages: [
        .local(path: ".."),
    ],
    settings: .settings(
        base: [
            "IPHONEOS_DEPLOYMENT_TARGET": "18.0",
            "SWIFT_VERSION": "6.0",
            "CODE_SIGN_IDENTITY": "-",
            "AD_HOC_CODE_SIGNING_ALLOWED": "YES",
        ]
    ),
    targets: [
        .target(
            name: "ChronoArchiveKitExample",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: appBundleID,
            deploymentTargets: .iOS("18.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "ChronoArchive",
                "NSSupportsLiveActivities": true,
                "UILaunchScreen": [:],
                "CFBundleURLTypes": [
                    [
                        "CFBundleURLName": .string(appBundleID),
                        "CFBundleURLSchemes": ["chronoarchive"],
                    ],
                ],
            ]),
            buildableFolders: [
                "Sources/App",
                "Sources/Shared",
            ],
            entitlements: .file(path: "Config/Example.entitlements"),
            dependencies: [
                .package(product: "ChronoArchiveKit"),
                .package(product: "ChronoArchiveSamples"),
                .target(name: "ChronoArchiveKitExampleWidget"),
            ]
        ),
        .target(
            name: "ChronoArchiveKitExampleWidget",
            destinations: [.iPhone, .iPad],
            product: .appExtension,
            bundleId: widgetBundleID,
            deploymentTargets: .iOS("18.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "ChronoArchive",
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.widgetkit-extension",
                ],
            ]),
            buildableFolders: [
                "Sources/WidgetExtension",
                "Sources/Shared",
            ],
            entitlements: .file(path: "Config/Example.entitlements"),
            dependencies: [
                .package(product: "ChronoArchiveExtension"),
                .package(product: "ChronoArchiveSamples"),
            ],
            settings: .settings(
                base: [
                    "APPLICATION_EXTENSION_API_ONLY": "YES",
                    "SKIP_INSTALL": "YES",
                    "CODE_SIGN_IDENTITY": "-",
                    "AD_HOC_CODE_SIGNING_ALLOWED": "YES",
                ]
            )
        ),
    ]
)
