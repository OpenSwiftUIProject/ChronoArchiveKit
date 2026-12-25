import AppIntents
import Foundation
import WidgetKit

// MARK: - IncrementChronoCounterIntent

/// Background `AppIntent` executed directly from the Home Screen widget via `SwiftUI.ArchivableButtonAppIntentModifier`
/// without launching the host app.
@available(iOS 17.0, macOS 14.0, visionOS 1.0, *)
struct IncrementChronoCounterIntent: AppIntent {
    static let title: LocalizedStringResource = "Increment Chrono Counter"
    static let description = IntentDescription("Increments the active interactive widget counter in place without opening the app.")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        try ExampleSharedStore.mutateVariable(key: "count", delta: 1, widgetID: "fx-interactive-press")
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
