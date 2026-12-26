import ActivityKit
import ChronoArchiveKit
import Foundation

// MARK: - PublishedLiveActivityAttributes

/// Minimal `ActivityAttributes` pairing an active Live Activity session with the shared App Group `ChronoDocument`.
struct PublishedLiveActivityAttributes: ActivityAttributes, Sendable {
    struct ContentState: Codable, Hashable, Sendable {
        var documentID: String
        var revision: Int
    }
}

// MARK: - PublishedLiveActivity

/// File-coordinated store for the document shown in the Lock Screen Banner and Dynamic Island Live Activity.
enum PublishedLiveActivity {
    private static let appGroupID = "group.org.openswiftuiproject.openswiftui.chronoarchivekit.example"

    static func load() throws -> ChronoDocument? {
        try coordinate(writing: false) { try read($0) }
    }

    @discardableResult
    static func startOrUpdate(_ document: ChronoDocument) async throws -> String {
        try coordinate(writing: true) { try write(document, to: $0) }
        let nextRevision = (Activity<PublishedLiveActivityAttributes>.activities.first?.content.state.revision ?? 0) + 1
        let state = PublishedLiveActivityAttributes.ContentState(
            documentID: document.id,
            revision: nextRevision
        )
        let content = ActivityContent(state: state, staleDate: nil)

        if let existing = Activity<PublishedLiveActivityAttributes>.activities.first {
            await existing.update(content)
            return existing.id
        }

        let activity = try Activity.request(
            attributes: PublishedLiveActivityAttributes(),
            content: content,
            pushType: nil
        )
        return activity.id
    }

    static func endAll() async {
        for activity in Activity<PublishedLiveActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Applies `action` to the active Live Activity document (if matching) and triggers an `Activity.update`.
    @discardableResult
    static func apply(_ action: ChronoVariableAction) async throws -> ChronoDocument? {
        let updated = try coordinate(writing: true) { url -> ChronoDocument? in
            guard var document = try read(url), action.apply(to: &document) else { return nil }
            try write(document, to: url)
            return document
        }
        if let updated, let active = Activity<PublishedLiveActivityAttributes>.activities.first {
            let nextState = PublishedLiveActivityAttributes.ContentState(
                documentID: updated.id,
                revision: active.content.state.revision + 1
            )
            await active.update(ActivityContent(state: nextState, staleDate: nil))
        }
        return updated
    }

    static var activeDocumentID: String? {
        Activity<PublishedLiveActivityAttributes>.activities.first?.content.state.documentID
    }

    // MARK: File access

    private static func read(_ url: URL) throws -> ChronoDocument? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(ChronoDocument.self, from: Data(contentsOf: url))
    }

    private static func write(_ document: ChronoDocument, to url: URL) throws {
        try JSONEncoder().encode(document).write(to: url, options: .atomic)
    }

    private static func coordinate<T>(writing: Bool, _ access: (URL) throws -> T) throws -> T {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            throw PublishedWidget.StoreError.missingAppGroup
        }
        let file = container.appendingPathComponent("published-live-activity.json")
        let coordinator = NSFileCoordinator()
        var result: Result<T, any Error>?
        var coordinationError: NSError?
        if writing {
            coordinator.coordinate(writingItemAt: file, options: .forReplacing, error: &coordinationError) { url in
                result = Result { try access(url) }
            }
        } else {
            coordinator.coordinate(readingItemAt: file, error: &coordinationError) { url in
                result = Result { try access(url) }
            }
        }
        guard let result else {
            throw coordinationError ?? CocoaError(.fileReadUnknown)
        }
        return try result.get()
    }
}
