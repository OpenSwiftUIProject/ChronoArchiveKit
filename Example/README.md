# ChronoArchiveKit Example

An iOS app and Widget Extension demonstrating the full loop for both **Home Screen Widgets** (`.chrono-timeline`) and **Live Activities** (`.activity-archive` across Lock Screen and Dynamic Island): preview a `ChronoDocument`, edit its JSON, publish it to the Home Screen, or start a live 60fps Dynamic Island & Lock Screen Live Activity.

## Run it

```sh
./setup.sh
```

Open `ChronoArchiveKitExample.xcworkspace` and run `ChronoArchiveKitExample` on an iOS 18+ Simulator (e.g. iPhone 16 Pro for Dynamic Island):
- Switch the preview surface picker between **Small**, **Medium**, **Lock Screen**, and **Island** (Expanded + Compact + Minimal).
- Tap **Use as Home Screen Widget** and add **Published Widget** from the Home Screen gallery.
- Tap **Start Live Activity** (for example on **Now Playing** for a continuous 60fps spinning vinyl & pulsing equalizer in Dynamic Island, or **Push-Ups** for an interactive `+10` `LiveActivityIntent` button), then lock or swipe home to see it live without timeline reloads.

## How it fits together

| File | Role |
| :--- | :--- |
| `Sources/Shared/PublishedWidget.swift` | Reads and writes the published Home Screen widget document in the App Group. |
| `Sources/Shared/PublishedLiveActivity.swift` | `ChronoPublishedActivityAttributes` + App Group storage for the active Live Activity `ChronoDocument`. |
| `Sources/Shared/ExampleAppIntents.swift` | `AddPushUpsIntent: LiveActivityIntent`, updating both the Home Screen widget and active Live Activity in place without opening the app. |
| `Sources/WidgetExtension/ExampleWidgetBundle.swift` | Registers `makeChronoShellWidgetConfiguration`, `makeChronoShellLiveActivityConfiguration`, and both `ChronoArchiveExtensionRuntime` providers. |
| `Sources/App/WidgetLibrary.swift` | App state, Home Screen publishing, `Activity<ChronoPublishedActivityAttributes>` lifecycle (`request`/`update`/`end`), and tap handling via `ChronoVariableAction`. |
| `Sources/App/GalleryView.swift`, `SampleDetailView.swift`, `DocumentEditor.swift` | Gallery, multi-surface Widget & Dynamic Island preview stage, and live JSON editor screens. |

The samples come from the `ChronoArchiveSamples` product.
