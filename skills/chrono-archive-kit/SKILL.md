---
name: chrono-archive-kit
description: >-
  Integrate and build Home Screen widgets (.chrono-timeline) and Lock Screen / Dynamic Island Live
  Activities (.activity-archive) with ChronoArchiveKit (ChronoArchiveCore, ChronoArchiveKit,
  ChronoArchiveExtension, and the optional OpenSwiftUI trait). Use whenever the user wants to
  add ChronoArchiveKit to an iOS/macOS/visionOS app, Widget Extension, or Swift server; generate
  dynamic JSON or @ChronoNodeBuilder Swift DSL widgets or Live Activities (including AI/LLM-generated
  or server-driven layouts); run continuous 60/120fps animations on Home Screen, Lock Screen, or
  Dynamic Island without timeline reload or ActivityKit update throttling (keyframe/bezier loops,
  CAFilter liquid metaballs, CABackdropLayer frosted glass, VariableBlurStyle, 3D m34 perspective
  cards, interactive AppIntent / LiveActivityIntent / URL hotspots); stream low-memory 0xD1561A71
  archives; or preview archives with ChronoPreviewView, ChronoDynamicIslandCompactPreviewView, or
  OpenSwiftUI live DisplayList playback.
---

# ChronoArchiveKit Integration Guide

`ChronoArchiveKit` compiles declarative `ChronoDocument` models (JSON or `@ChronoNodeBuilder` Swift DSL) and low-level `DisplayList` trees directly into `.chrono-timeline` widget archives and 72-state `.activity-archive` Live Activity archives (`0xD1561A71`) without constructing a SwiftUI `ViewGraph`.

## 1. Choose the Right Product & Trait

Select the minimum product set needed for each target:

| Target Role | Product / Trait | Notes |
| :--- | :--- | :--- |
| **Host App (iOS / macOS / visionOS)** | `ChronoArchiveKit` | Includes `ChronoDocument` & `ChronoLiveActivitySpec` JSON/DSL, `ChronoArchiveCompiler` (`compile` + `compileLiveActivity`), `ChronoVariableAction`, `ChronoPreviewView`, and `ChronoDynamicIslandCompactPreviewView`. Uses only public SDK frameworks. |
| **Demo or test target** | `ChronoArchiveSamples` | Sample documents (`ChronoSample`), including multi-surface animated/interactive Live Activities (`nowPlaying`, `pushUps`). |
| **Server / CLI Generator** | `ChronoArchiveKit` or `ChronoArchiveCore` | Use `ChronoArchiveKit` for JSON → `.chrono-timeline` / `.activity-archive` compilation, or `ChronoArchiveCore` for zero-UI `0xD1561A71` container + Protobuf streaming. |
| **Widget Extension** | `ChronoArchiveExtension` | Re-exports `ChronoArchiveKit` + `ChronoArchiveCore`. Provides `makeChronoShellWidgetConfiguration`, `makeChronoShellLiveActivityConfiguration`, and `ChronoArchiveExtensionRuntime`. |
| **1:1 `DisplayList` Host / Inspector** | `ChronoArchiveKit` with `traits: ["OpenSwiftUI"]` | Unlocks `ChronoOpenSwiftUIPlayer` and `ChronoOpenSwiftUIPreviewView` (`OpenSwiftUI._ArchivedViewStates` live playback). Keep disabled in Widget Extensions to preserve minimal binary and memory footprint. |

> **Distribution boundary**: `ChronoArchiveCore` and `ChronoArchiveKit` use strictly public Apple SDK APIs. `ChronoArchiveExtension` hooks `WidgetKit`'s internal extension XPC archive file descriptor session at runtime and is intended for local development, prototyping, enterprise/internal apps, and research builds—not App Store Widget Extensions.

### `Package.swift` Dependency Wiring

```swift
dependencies: [
    .package(
        url: "https://github.com/OpenSwiftUIProject/ChronoArchiveKit.git",
        from: "0.0.1"
        // Add `traits: ["OpenSwiftUI"]` ONLY in inspector/host tools that want OpenSwiftUI playback
    ),
]
```

## 2. Core Integration Workflows

### Workflow A: Host App + Dynamic Widget Extension (App Group Loop)

Use a shared App Group container (e.g. `group.<team>.<app>`) so the host app writes a `ChronoDocument` JSON file (or pre-compiled `.chrono-timeline` bytes) and triggers `WidgetCenter.shared.reloadTimelines(ofKind:)`.

1. **Entitlements**: Add the exact same `com.apple.security.application-groups` identifier to both the Host App target and the Widget Extension target.
2. **Widget Extension target (`import ChronoArchiveExtension`)**:
   - Install the document provider once inside `WidgetBundle.init()` (or `Widget.init()`).
   - Use `makeChronoShellWidgetConfiguration(kind:displayName:description:families:)` so `WidgetKit` emits a near-zero-memory `Color.clear` shell archive carrying authentic host metrics (`targetSize`, `family`, `colorScheme`, `widgetRenderScheme`), which `ChronoArchiveExtensionRuntime` replaces in-flight with the compiled `0xD1561A71` archive:

   ```swift
   import ChronoArchiveExtension
   import SwiftUI
   import WidgetKit

   let widgetKind = "com.example.app.dynamic-widget"
   let appGroupID = "group.com.example.app"

   struct DynamicArchiveWidget: Widget {
       var body: some WidgetConfiguration {
           makeChronoShellWidgetConfiguration(
               kind: widgetKind,
               displayName: "Dynamic Widget",
               description: "Rendered from a compiled ChronoDocument archive.",
               families: [.systemSmall, .systemMedium, .systemLarge]
           )
       }
   }

   @main
   struct AppWidgetBundle: WidgetBundle {
       init() {
           ChronoArchiveExtensionRuntime.installDocumentProvider { context in
               // Returning nil keeps the empty shell widget for this request.
               guard let containerURL = FileManager.default
                   .containerURL(forSecurityApplicationGroupIdentifier: appGroupID),
                   let data = try? Data(contentsOf: containerURL.appendingPathComponent("active-widget.json"))
               else {
                   return nil
               }
               return try? JSONDecoder().decode(ChronoDocument.self, from: data)
           }
       }

       var body: some Widget {
           DynamicArchiveWidget()
       }
   }
   ```

   > If your server pre-compiles `.chrono-timeline` bytes instead of sending JSON, use `ChronoArchiveExtensionRuntime.installRawArchiveProvider { context in ... }` and return the `Data` directly.

3. **Host App preview & interactive hotspot handling**:
   - Preview the active `ChronoDocument` in SwiftUI with `ChronoPreviewView(document:family:onTapHotspot:)`.
   - Handle widget button taps (`ChronoNode.linkButton`) via `.onOpenURL { url in ... }` on the root SwiftUI scene. Build the button URL with `ChronoVariableAction(documentID:key:delta:).urlString(scheme:)`, decode it with `ChronoVariableAction(url:)`, and call `apply(to:)`. Then write the updated JSON back to the App Group file, and call `WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)`.

4. **Buttons that run without opening the app**: Declare an `AppIntent` in both targets, seed it from the shell widget, and set `appIntent` to its type name on the `linkButton`. The button falls back to its `url` when no seeded intent matches.

   ```swift
   makeChronoShellWidgetConfiguration(kind: widgetKind, displayName: "Dynamic Widget", description: "…") {
       ChronoIntentSeedButton(intent: AddCupIntent())
   }
   ```

   The intent runs in the extension process, so coordinate file access with the host app. See `Example/Sources/Shared/PublishedWidget.swift`.

### Workflow A.2: Lock Screen & Dynamic Island Live Activities (`.activity-archive`)

Continuous `DisplayList.Effect.animation` loops (`EffectGroupNode`) run natively on SpringBoard's CoreAnimation render server inside Live Activities—meaning a single `Activity.request` / `Activity.update` renders smooth 60/120fps motion on Lock Screen and Dynamic Island **without** hitting `ActivityKit` high-frequency push/update throttling.

1. **Host App `Info.plist`**: Set `NSSupportsLiveActivities = true` (`YES`), and share an `ActivityAttributes` struct between the Host App and Widget Extension.
2. **Authoring surfaces (`ChronoDocument.liveActivity`)**:
   - Optionally populate `liveActivity: ChronoLiveActivitySpec` on `ChronoDocument` to customize `banner` (`374 × 144`, JSON alias `"lockScreen"`), `small` (`158 × 74`, JSON alias `"supplementalSmall"`), `expanded` (`374 × 148`, keeping `x: 124...250, y: 0...40` clear of the TrueDepth cutout), `compactLeading` (`64 × 36.67`), `compactTrailing` (`56 × 36.67`), `minimal` (`36 × 36.67`), `keyColor`, and `activityURL`.
   - When `liveActivity` is `nil`, `ChronoArchiveCompiler.compileLiveActivity` automatically derives balanced Lock Screen and Dynamic Island layouts from the document's primary entry.
3. **Widget Extension target (`import ChronoArchiveExtension`)**:
   - Register `ChronoArchiveExtensionRuntime.installLiveActivityProvider { context in ... }` inside `WidgetBundle.init()`. Use `context.activitySnapshot(of: MyAttributes.self)` if you need the typed `ActivityAttributes` or `ContentState` from `ActivityWidgetRequest`.
   - Add `makeChronoShellLiveActivityConfiguration(for:layout:templateControls:)` to `WidgetBundle.body` (passing either a fixed `ChronoLiveActivityShellLayout` or `{ context in ChronoLiveActivityShellLayout(matching: doc) }`). For zero-launch buttons that work on **both** Home Screen widgets and Live Activities, conform your intent to `LiveActivityIntent` (which refines `AppIntent`) and seed it via `ChronoIntentSeedButton`:

   ```swift
   import ActivityKit
   import ChronoArchiveExtension
   import SwiftUI
   import WidgetKit

   struct LivePlayerWidget: Widget {
       var body: some WidgetConfiguration {
           makeChronoShellLiveActivityConfiguration(
               for: PlayerActivityAttributes.self,
               layout: .init(bannerHeight: 144, expandedBottomHeight: 88)
           ) {
               ChronoIntentSeedButton(intent: NextTrackIntent()) // conforms to LiveActivityIntent
           }
       }
   }
   ```

4. **Host App preview & `ActivityKit` lifecycle**:
   - Preview Lock Screen and Dynamic Island surfaces in SwiftUI with `ChronoPreviewView(document:liveActivitySurface:)` and `ChronoDynamicIslandCompactPreviewView(document:)`.
   - Start or refresh the Live Activity by writing the updated `ChronoDocument` JSON to the App Group container and calling `Activity<PlayerActivityAttributes>.request(...)` or `await activity.update(ActivityContent(state: ..., staleDate: nil))`.

### Workflow B: AI / LLM or Server-Generated Widget JSON

When connecting an LLM (Gemini, Claude, OpenAI, local models) or backend template service to generate `ChronoDocument` JSON:

- Read [references/json-schema-and-nodes.md](references/json-schema-and-nodes.md) for the complete `ChronoDocument` JSON schema, all 11 `ChronoNode` types, accepted type aliases, variable interpolation (`{{variable}}`, `{{id}}`, `stateKey`), and a ready-to-embed LLM system prompt template.
- Always validate untrusted/LLM JSON by decoding `ChronoDocument` and dry-running `try ChronoArchiveCompiler.compile(document:)` before persisting or pushing to `WidgetCenter`.

### Workflow C: 60/120fps Animations, GPU `CAFilter`s & Glass Cards

When building continuous animations or optical effects that standard static SwiftUI widgets cannot express:

- Read [references/archive-effects-and-boundaries.md](references/archive-effects-and-boundaries.md) for exact recipes covering:
  1. Unbounded 60/120fps `Offset`, `Scale`, `Rotation`, and `Opacity` animations (`EffectGroupNode`)
  2. Real-time liquid Metaball fusion (`compositingGroup: true` + `blurRadius` + `alphaThreshold`)
  3. Live `CABackdropLayer` frosted glass (`ChronoNode.backdropGlass`) + progressive `VariableBlurSpec`
  4. 3D `CATransform3D` `m34` perspective cards (`Rotation3DSpec`)
  5. Low-level `DisplayListArchiveBuilder` custom Protobuf assembly

### Workflow D: Live 1:1 `OpenSwiftUI` Playback (`OpenSwiftUI` Trait)

In macOS/iOS companion tools or tests that enable `traits: ["OpenSwiftUI"]`:

- Use `ChronoOpenSwiftUIPreviewView(archiveData:stateIndex:targetSize:isDarkAppearance:)` (or `init(document:family:isDarkAppearance:)`) to host real `OpenSwiftUI._ArchivedViewStates` inside SwiftUI.
- Use `ChronoOpenSwiftUIPlayer.inspectStates(in:)` and `ChronoOpenSwiftUIPlayer.renderCGImage(from:stateIndex:scale:)` for automated verification.
- `ChronoOpenSwiftUIPlayer.normalizeArchiveData(_:)` uses `ChronoArchiveFactoryNormalizer` to rewrite `SwiftUI.*` and `WidgetKit.*` `CodableViewFactory` IDs in-memory so stock `OpenSwiftUI` decodes both `ChronoArchiveKit` output and system `.chrono-timeline` files without custom `OpenSwiftUI` patches.

## 3. Critical Layout & Architecture Rules (Avoid Common Bugs)

1. **Design Canvas Coordinates**:
   - Default `ChronoDocument` design canvas is **`338 × 158` pt** (`systemMedium`).
   - If `smallNodes` is provided on an entry, its coordinate basis is **`158 × 158` pt** (`systemSmall`).
   - If `largeNodes` is provided on an entry, its coordinate basis is **`338 × 354` pt** (`systemLarge`).
   - When `smallNodes` / `largeNodes` are omitted, `ChronoTimelineEntry.resolvedNodes` automatically scales `nodes` proportionally from `(designWidth, designHeight)` to `request.targetSize`.
2. **`EffectGroupNode.children` Use Group-Local Coordinates**:
   - Inside `ChronoNode.effectGroup(x: gx, y: gy, width: gw, height: gh) { ... }`, child node `(x, y)` or `(cx, cy)` coordinates are **relative to `(0, 0)` of the effect group**—NOT root canvas coordinates! Subtract `(gx, gy)` when wrapping existing nodes in an `effectGroup`.
3. **Z-Order Matters for `backdropGlass` and Animations**:
   - `ChronoArchiveCompiler` batches consecutive static nodes (`roundedRect`, `circle`, `text`, `badge`, `progressBar`, `ringGauge`, `sparkline`, `airmailStripe`) into `@3x` transparent PNG `DisplayList` image layers, splitting batches automatically around dynamic nodes (`effectGroup`, `backdropGlass`, `linkButton`).
   - Place animated background orbs/shapes **before** `ChronoNode.backdropGlass` in the `nodes` array so `CABackdropLayer` refracts them, and place foreground labels or `linkButton`s **after** `backdropGlass` so they remain crisp on top.
4. **Never Emit Custom `RBShader` Archive Payloads**:
   - iOS 18+ blocks archived custom Metal `RBShader` deserialization in host processes (`RBCodableError Code=-1`). Always implement optical/liquid effects via `CAFilter` (`blurRadius`, `alphaThreshold`, `variableBlur`) and `backdropGlass`.

## 4. Verification Checklist

Before finishing an integration task, verify:

1. **Compile & container sanity check** (runs in `swift test` without a simulator):
   ```swift
   let report = try ChronoArchiveCompiler.compile(document: doc)
   assert(ChronoArchiveReader.isValidArchive(report.archiveData))
   assert(report.stateCount >= 2)
   ```
2. **Bundle & Kind consistency**: Confirm `widgetKind` passed to `makeChronoShellWidgetConfiguration(kind:)` matches `WidgetCenter.shared.reloadTimelines(ofKind:)`, and `NSExtensionPointIdentifier` in the extension `Info.plist` is `com.apple.widgetkit-extension`.
3. **Simulator smoke test** (when an iOS Simulator is requested): Install the host app (`xcrun simctl install booted <App.app>`), launch it once so `chronod` registers the embedded Widget Extension, then add the widget on the Home Screen.
