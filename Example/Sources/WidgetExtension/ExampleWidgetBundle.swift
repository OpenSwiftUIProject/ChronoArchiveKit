import ChronoArchiveExtension
import ChronoArchiveSamples
import SwiftUI
import WidgetKit

@main
struct ExampleWidgetBundle: WidgetBundle {
    init() {
        ChronoArchiveExtensionRuntime.installDocumentProvider { _ in
            (try? PublishedWidget.load()) ?? ChronoSample.nowPlaying(urlScheme: PublishedWidget.urlScheme).document
        }
    }

    var body: some Widget {
        PublishedDocumentWidget()
    }
}

struct PublishedDocumentWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellWidgetConfiguration(
            kind: PublishedWidget.kind,
            displayName: "Published Widget",
            description: "Shows the widget you last published from the app.",
            families: [.systemSmall, .systemMedium]
        )
    }
}
