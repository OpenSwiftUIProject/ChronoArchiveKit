import ChronoArchiveExtension
import SwiftUI
import WidgetKit

struct ChronoActiveFXWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellWidgetConfiguration(
            kind: ExampleWidgetSlot.active.rawValue,
            displayName: "Chrono Active FX",
            description: "Displays the active 0xD1561A71 widget document compiled by ChronoArchiveKit."
        ) {
            ChronoIntentSeedButton(intent: IncrementChronoCounterIntent())
        }
    }
}

struct ChronoPinnedSlotWidget: Widget {
    var body: some WidgetConfiguration {
        makeChronoShellWidgetConfiguration(
            kind: ExampleWidgetSlot.slot1.rawValue,
            displayName: "Chrono Pinned Slot",
            description: "Secondary Home Screen slot for side-by-side animated widget comparison."
        ) {
            ChronoIntentSeedButton(intent: IncrementChronoCounterIntent())
        }
    }
}

@main
struct ChronoArchiveExampleWidgetBundle: WidgetBundle {
    init() {
        ChronoArchiveExtensionRuntime.installDocumentProvider { context in
            ExampleSharedStore.load(forKind: context.widgetKind)
        }
    }

    var body: some Widget {
        ChronoActiveFXWidget()
        ChronoPinnedSlotWidget()
    }
}
