import AppIntents
import ChronoArchiveKit
import WidgetKit

/// Counts push-ups from the Home Screen, Lock Screen, or Dynamic Island without opening the app.
///
/// Both `PublishedDocumentWidget` and `PublishedDocumentLiveActivity` seed this intent so the compiler can attach it.
struct AddPushUpsIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Add Push-Ups"
    static let description = IntentDescription("Adds 10 push-ups to today’s count.")

    func perform() async throws -> some IntentResult {
        let action = ChronoVariableAction(documentID: "push-ups", key: "count", delta: 10)
        try PublishedWidget.apply(action)
        _ = try? await PublishedLiveActivity.apply(action)
        return .result()
    }
}
