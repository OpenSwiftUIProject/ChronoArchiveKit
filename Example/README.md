# ChronoArchiveKit Example

An iOS app and Widget Extension that show the full loop: preview a `ChronoDocument`, publish it, and tap it on the Home Screen.

## Run it

```sh
./setup.sh
```

Open `ChronoArchiveKitExample.xcworkspace`, run `ChronoArchiveKitExample` on an iOS 18+ Simulator, pick a widget, and choose **Use as Home Screen Widget**. Then add **Published Widget** from the Home Screen's widget gallery.

## How it fits together

| File | Role |
| :--- | :--- |
| `Sources/Shared/PublishedWidget.swift` | Reads and writes the published document in the App Group. |
| `Sources/WidgetExtension/ExampleWidgetBundle.swift` | Hands that document to `ChronoArchiveExtensionRuntime`, which compiles it. |
| `Sources/App/WidgetLibrary.swift` | App state, publishing, and widget taps decoded with `ChronoVariableAction`. |
| `Sources/App/GalleryView.swift`, `SampleDetailView.swift`, `DocumentEditor.swift` | Gallery, detail, and JSON editor screens. |

The widgets come from the `ChronoArchiveSamples` product. Each one demonstrates a single archive effect.
