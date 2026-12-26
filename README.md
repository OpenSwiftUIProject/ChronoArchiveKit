# ChronoArchiveKit

[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FOpenSwiftUIProject%2FChronoArchiveKit%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/OpenSwiftUIProject/ChronoArchiveKit) [![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FOpenSwiftUIProject%2FChronoArchiveKit%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/OpenSwiftUIProject/ChronoArchiveKit)

`ChronoArchiveKit` is a Swift toolkit for reading, building, previewing, and compiling `.chrono-timeline` widget archives and `.activity-archive` Live Activity archives (`0xD1561A71`) directly—bypassing static SwiftUI `ViewGraph` evaluation to enable server/AI-driven layouts, continuous 60/120fps animations without `ActivityKit` push/update throttling, and low-memory archive streaming.

## Highlights

- **Zero-ViewGraph Widget & Live Activity Compilation**: Streams 16-byte aligned `0xD1561A71` attachment containers (`.chrono-timeline` and 72-state `CompositeViewStates` `.activity-archive`) with SHA-256 deduplication, keeping Widget Extension memory usage minimal across large environment matrices.
- **Lock Screen & Dynamic Island Ready**: Author explicit surfaces (`banner`, `small`, `expanded`, `compactLeading`, `compactTrailing`, `minimal`) via `ChronoLiveActivitySpec`, or compile any `ChronoDocument` directly with balanced automatic fallback layouts.
- **Dynamic JSON & Declarative Swift DSL**: Author widgets and Live Activities via `Codable` JSON payloads (ideal for remote templates or LLM generation) or type-safe `@ChronoNodeBuilder` Swift syntax, complete with `{{variable}}` interpolation and size-adaptive layouts.
- **Archive-Level `DisplayList` Animations & Filters**:
  - Continuous 60/120fps `DisplayList.Effect.animation` loops (`Offset`, `Scale`, `Rotation`, `Opacity` + `BezierAnimation` + unbounded `RepeatAnimation`) running on `CALayer` with zero timeline reloads or `Activity.update` throttling
  - Real-time GPU `CAFilter` compositions (`CompositingGroup` + `blur` + `alphaThreshold` liquid Metaballs)
  - Live `CABackdropLayer` frosted glass (`DisplayList.Content.Value.backdrop`) and alpha-masked `VariableBlurStyle` progressive blur
  - 3D perspective foreshortening (`_Rotation3DEffect` `m34` transforms)
  - Coordinate-targeted interactive tap hotspots (`SwiftUI.ArchivableLinkModifier`, `SwiftUI.ArchivableButtonAppIntentModifier`, and `WidgetKit.WidgetURLModifier`)
- **Cross-Platform Live Preview**: Drop-in `ChronoPreviewView` and `ChronoDynamicIslandCompactPreviewView` render `@3x` Retina CoreGraphics + CoreText previews (including Dynamic Island TrueDepth bezels) with live `TimelineView` animation playback and interactive hotspot hit-testing on iOS, macOS, and visionOS.

## Package Products

| Product | Description |
| :--- | :--- |
| **`ChronoArchiveCore`** | Cross-platform (Apple + Linux) pure-Swift `0xD1561A71` container reader/writer (`ChronoArchiveReader`, `ChronoArchiveWriter`), Protobuf wire encoder/reader, widget & Live Activity (`CompositeViewStates`) template metadata extractors, factory ID normalizer, and low-level `DisplayListArchiveBuilder`. |
| **`ChronoArchiveKit`** | High-level `ChronoDocument` & `ChronoLiveActivitySpec` JSON schema, `@ChronoNodeBuilder` Swift DSL, `@3x` CoreGraphics/CoreText renderer, `ChronoArchiveCompiler` (`compile` + `compileLiveActivity`), `ChronoVariableAction` tap links, and SwiftUI `ChronoPreviewView` / `ChronoDynamicIslandCompactPreviewView`. |
| **`ChronoArchiveSamples`** | Sample widget & Live Activity documents (`ChronoSample`), one per archive effect. Link it from demos and tests, not from shipping targets. |
| **`ChronoArchiveExtension`** | Optional, explicitly opt-in Widget Extension bridge (`ChronoArchiveExtensionRuntime`, `makeChronoShellWidgetConfiguration`, and `makeChronoShellLiveActivityConfiguration`) that commits compiled `.chrono-timeline` and `.activity-archive` payloads into active `chronod` file descriptor promises. |

> **Distribution Note**: `ChronoArchiveCore` and `ChronoArchiveKit` rely strictly on public Apple SDK frameworks. `ChronoArchiveExtension` interacts with `WidgetKit`'s internal extension XPC request file handles at runtime and is intended for local development, prototyping, and non-App Store / research builds.

## Installation

Add `ChronoArchiveKit` to your `Package.swift`:

```swift
dependencies: [
    .package(
        url: "https://github.com/OpenSwiftUIProject/ChronoArchiveKit.git",
        from: "0.0.1"
    ),
]
```

Add `ChronoArchiveKit` to your app or server target, and optionally `ChronoArchiveExtension` to your Widget Extension target:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "ChronoArchiveKit", package: "ChronoArchiveKit"),
    ]
),
.target(
    name: "MyWidgetExtension",
    dependencies: [
        .product(name: "ChronoArchiveExtension", package: "ChronoArchiveKit"),
    ]
),
```

### AI Coding Agent Skill

`ChronoArchiveKit` ships an agent-ready integration skill ([`skills/chrono-archive-kit/SKILL.md`](skills/chrono-archive-kit/SKILL.md)) with full `ChronoDocument` JSON schemas, LLM system-prompt templates, App Group extension recipes, and 60/120fps `DisplayList` effect patterns for Claude Code, Codex, Cursor, and Antigravity:

```sh
npx skills add OpenSwiftUIProject/ChronoArchiveKit
```

## Quick Start

### 1. Build a Dynamic Animated Widget (Swift DSL or JSON)

```swift
import ChronoArchiveKit

let document = ChronoDocument(
    id: "vinyl-player",
    title: "Midnight Synth",
    background: ChronoGradient(colors: ["#0F172A", "#1E1B4B"]),
    variables: ["track": 1]
) {
    // Keeps turning without timeline reloads
    ChronoNode.effectGroup(
        x: 217, y: 27, width: 104, height: 104,
        rotationAnimation: .spin(period: 4.2)
    ) {
        ChronoNode.circle(.init(cx: 52, cy: 52, radius: 47, fill: "#090D16", stroke: "#334155", lineWidth: 1.5))
        ChronoNode.roundedRect(.init(x: 49, y: 7, width: 6, height: 14, cornerRadius: 3, fill: "#38BDF8"))
        ChronoNode.circle(.init(cx: 52, cy: 52, radius: 18, fill: "#10B981"))
    }

    ChronoNode.text(.init(
        text: "Track #{{track}}",
        x: 16, y: 48, fontSize: 18, weight: .bold, design: .rounded,
        color: "#F8FAFC", maxWidth: 185
    ))

    // Native ArchivableLinkModifier tap hotspot
    ChronoNode.linkButton(.init(
        x: 16, y: 114, width: 132, height: 30,
        label: "Next Track +1", icon: .play,
        background: "#10B981", foreground: "#022C22",
        url: ChronoVariableAction(documentID: "vinyl-player", key: "track").urlString(scheme: "myapp")
    ))
}

let report = try ChronoArchiveCompiler.compile(document: document)
print("Compiled \(report.archiveData.count) bytes (\(report.stateCount) states)")
```

Or decode directly from a remote/LLM JSON payload:

```swift
let document = try JSONDecoder().decode(ChronoDocument.self, from: jsonData)
```

### 2. Preview Live in SwiftUI

```swift
import ChronoArchiveKit
import SwiftUI

struct WidgetStudioView: View {
    @State var document: ChronoDocument

    var body: some View {
        ChronoPreviewView(document: document, family: .systemMedium) { url in
            ChronoVariableAction(url: url)?.apply(to: &document)
        }
        .frame(maxWidth: 338)
    }
}
```

The preview approximates blur, alpha threshold, backdrop glass, and 3D rotation with Core Image. Use the `OpenSwiftUI` trait below when you need the archive itself played back. Handle taps on the Home Screen widget the same way, from `.onOpenURL`.

### 3. Serve from a Zero-ViewGraph Widget Extension

Link `ChronoArchiveExtension` in your Widget Extension target—no Objective-C bridging header required:

```swift
import ChronoArchiveExtension
import SwiftUI
import WidgetKit

struct DynamicFXWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellWidgetConfiguration(
            kind: "com.example.dynamic-fx",
            displayName: "Dynamic FX Widget",
            description: "Rendered directly from a compiled 0xD1561A71 archive."
        )
    }
}

    @main
struct MyWidgetBundle: WidgetBundle {
    init() {
        ChronoArchiveExtensionRuntime.installDocumentProvider { context in
            // Return any ChronoDocument, such as JSON the app saved to a shared App Group
            loadSharedDocument()
        }
        ChronoArchiveExtensionRuntime.installLiveActivityProvider { context in
            // Compile any ChronoDocument across Lock Screen & Dynamic Island (.activity-archive)
            loadSharedLiveActivityDocument()
        }
    }

    var body: some Widget {
        DynamicFXWidget()
        DynamicLiveActivityWidget()
    }
}
```

### 3b. Compile & Serve 60/120fps Live Activities (Lock Screen + Dynamic Island)

Add an optional `liveActivity: ChronoLiveActivitySpec` to your `ChronoDocument` (or let `ChronoArchiveCompiler.compileLiveActivity` derive balanced Lock Screen and Dynamic Island layouts automatically), then pair `makeChronoShellLiveActivityConfiguration` with `ChronoArchiveExtensionRuntime.installLiveActivityProvider` (remembering `NSSupportsLiveActivities = YES` in the host app's `Info.plist`):

```swift
import ActivityKit
import ChronoArchiveExtension
import SwiftUI
import WidgetKit

struct NowPlayingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var revision: Int
    }
}

struct DynamicLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellLiveActivityConfiguration(
            for: NowPlayingAttributes.self,
            layout: .init(bannerHeight: 144, expandedBottomHeight: 88)
        ) {
            // Optional: seed LiveActivityIntent buttons for zero-launch interactions
            ChronoIntentSeedButton(intent: NextTrackIntent())
        }
    }
}
```

Preview Lock Screen and Dynamic Island surfaces directly in SwiftUI:

```swift
ChronoPreviewView(document: document, liveActivitySurface: .lockScreenBanner)
ChronoPreviewView(document: document, liveActivitySurface: .dynamicIslandExpanded)
ChronoDynamicIslandCompactPreviewView(document: document)
```

### 4. Live 1:1 `DisplayList` Playback with the `OpenSwiftUI` Trait

By default, `ChronoArchiveKit` does not compile or link `OpenSwiftUI`. Enable the optional `OpenSwiftUI` package trait to decode and host `.chrono-timeline` archives directly through `OpenSwiftUI`'s native `_ArchivedViewStates` and `DisplayList` renderer (including live CoreAnimation `EffectAnimator` loops, `CAFilter` passes, and `CABackdropLayer` materials):

```swift
.package(
    url: "https://github.com/OpenSwiftUIProject/ChronoArchiveKit.git",
    from: "0.0.1",
    traits: ["OpenSwiftUI"]
)
```

Or from the command line:

```sh
swift test --traits OpenSwiftUI
```

> To build and test against a local `OpenSwiftUI` `main` checkout (`#1334`+), pass `CHRONOARCHIVEKIT_OPENSWIFTUI_PATH=/path/to/OpenSwiftUI` (and `OPENSWIFTUI_USE_LOCAL_DEPS=1` when using sibling checkouts).

Once enabled, embed `ChronoOpenSwiftUIPreviewView` in SwiftUI or inspect/render archives via `ChronoOpenSwiftUIPlayer`:

```swift
import ChronoArchiveKit
import SwiftUI

struct NativeArchiveStage: View {
    let archiveData: Data

    var body: some View {
        ChronoOpenSwiftUIPreviewView(
            archiveData: archiveData,
            stateIndex: 0,
            isDarkAppearance: true
        )
        .frame(width: 338, height: 158)
    }
}
```

### 5. Low-Level `DisplayList` Protobuf Construction (`ChronoArchiveCore`)

If you prefer full manual control without the `ChronoDocument` layer, use `ChronoArchiveCore` directly:

```swift
import ChronoArchiveCore
import CoreGraphics

let writer = ChronoArchiveWriter()
let rect = CGRect(x: 0, y: 0, width: 158, height: 158)

let fill = DisplayListArchiveBuilder.encodeColorFillItem(
    color: ChronoRGBA(hex: "#38BDF8"),
    frame: CGRect(x: 44, y: 44, width: 70, height: 70),
    identity: 1
)
let pulsing = DisplayListArchiveBuilder.encodeScaleAnimationItem(
    fromScale: CGSize(width: 0.85, height: 0.85),
    toScale: CGSize(width: 1.15, height: 1.15),
    animation: .infiniteEaseInOut(duration: 1.6),
    childItems: [fill],
    frame: rect,
    identity: 2
)
let stateBytes = DisplayListArchiveBuilder.encodeState(size: rect.size, rootItems: [pulsing])
let stateIndex = writer.addAttachment(stateBytes)
```

## Supported Archive Operators & Platform Boundaries

| Capability | `DisplayList` Wire Path | Host Behavior (iOS 17 / 18+) |
| :--- | :--- | :--- |
| Continuous 60/120fps Animations | `Effect` Tag `11` (`CodableEffectAnimation` + `RepeatAnimation`) | Runs natively on `CALayer` (`position`, `transform.scale`, `transform.rotation.z`, `opacity`) without timeline reloads |
| Liquid Metaball Droplets | `Effect` Tag `2` (`CompositingGroup`) + Tag `9/1` (`blur`) + Tag `9/21` (`alphaThreshold`) | Real-time `CAFilter` alpha field blurring and contour thresholding |
| Live Frosted Glass | `Content` Tag `11` (`BackdropEffect`) | Instantiates `CABackdropLayer` refracting underlying animated layers |
| Progressive Optical Blur | `Effect` Tag `9/18` (`VariableBlurStyle`) | Alpha-masked `CAFilter.variableBlur` |
| 3D Perspective Tilt | `Effect` Tag `22` (`_Rotation3DEffect.Data`) | Applies `CATransform3D` with `m34` foreshortening |
| Interactive Tap Hotspots | `Effect` Tag `12` (`SwiftUI.ArchivableLinkModifier`) + Tag `10` (`Properties`) | Independent deep-link hit regions per button |
| Button Press Feedback | Item Tag `5` (`states`) with a scaled `Effect` Tag `7` branch | Set `pressScale` on a `linkButton`; the host switches states on touch |
| App Intent Buttons | `Effect` Tag `12` (`SwiftUI.ArchivableButtonAppIntentModifier`) | Runs the intent without opening the app. Seed it with `ChronoIntentSeedButton` and name it in `appIntent` |
| Custom Metal Shaders | `Effect` Tag `9/17` (`RBShader`) | **Blocked by OS**: iOS 18.5 `RenderBox` rejects archived shader deserialization (`RBCodableError Code=-1`). Prefer `CAFilter` operators above. |

## Example App

[`Example/`](Example/) contains a Tuist-managed iOS app and embedded Widget Extension that preview the `ChronoArchiveSamples` gallery across Small, Medium, Lock Screen Banner, and Dynamic Island surfaces, publish widgets to the Home Screen, start/update/end live 60fps Live Activities, handle interactive `LiveActivityIntent` & URL taps, and edit `ChronoDocument` JSON live:

```sh
Example/setup.sh
```

Then open `Example/ChronoArchiveKitExample.xcworkspace` and run the `ChronoArchiveKitExample` scheme on an iOS 18+ Simulator.

## License

`ChronoArchiveKit` is released under the [MIT License](LICENSE).
