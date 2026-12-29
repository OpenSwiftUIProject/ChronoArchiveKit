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

## Inspect a device build in ChronoExplorer

Run the example on an iPhone using development signing and an App Group shared by the app and extension. In a sample, choose **Small**, **Medium**, **Lock Screen** or **Island**, then tap **Export to ChronoExplorer** under **Compiled archive**. The app writes the displayed compilation to `Documents/ChronoExplorer`. Small and Medium produce separate files. Both Live Activity surfaces use the same multi-surface file.

In [ChronoExplorer](https://github.com/OpenSwiftUIProject/ChronoExplorer) on the Mac, choose **File → Import from iPhone…**, select your device and the example app, then use the default folder. The app exports a compiled sample on demand. Publishing a widget or starting a Live Activity is optional.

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
