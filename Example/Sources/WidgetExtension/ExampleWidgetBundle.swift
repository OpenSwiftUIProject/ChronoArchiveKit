import ActivityKit
import ChronoArchiveExtension
import ChronoArchiveSamples
import SwiftUI
import WidgetKit

@main
struct ExampleWidgetBundle: WidgetBundle {
    init() {
        ChronoArchiveExtensionRuntime.installDocumentProvider { _ in
            (try? PublishedWidget.load())
                ?? ChronoSample.nowPlaying(urlScheme: PublishedWidget.urlScheme).document
        }
        ChronoArchiveExtensionRuntime.installLiveActivityProvider { _ in
            (try? PublishedLiveActivity.load())
                ?? ChronoSample.nowPlaying(urlScheme: PublishedWidget.urlScheme).document
        }
    }

    var body: some Widget {
        PublishedDocumentWidget()
        PublishedDocumentLiveActivity()
    }
}

struct PublishedDocumentWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellWidgetConfiguration(
            kind: PublishedWidget.kind,
            displayName: "Published Widget",
            description: "Shows the widget you last published from the app.",
            families: [.systemSmall, .systemMedium]
        ) {
            ChronoIntentSeedButton(intent: AddPushUpsIntent())
        }
    }
}

struct PublishedDocumentLiveActivity: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellLiveActivityConfiguration(
            for: PublishedLiveActivityAttributes.self,
            layout: { _ in
                let document = (try? PublishedLiveActivity.load())
                    ?? ChronoSample.nowPlaying(urlScheme: PublishedWidget.urlScheme).document
                return ChronoLiveActivityShellLayout(matching: document)
            }
        ) {
            ChronoIntentSeedButton(intent: AddPushUpsIntent())
        }
    }
}
