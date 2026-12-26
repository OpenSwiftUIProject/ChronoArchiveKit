import ChronoArchiveKit
import Foundation

/// The document shown on the Home Screen, shared by the app and the widget extension through their App Group.
enum PublishedWidget {
    static let kind = "org.openswiftuiproject.openswiftui.chronoarchivekit.example.published"
    static let urlScheme = "chronoarchive"

    private static let appGroupID = "group.org.openswiftuiproject.openswiftui.chronoarchivekit.example"

    enum StoreError: LocalizedError {
        case missingAppGroup

        var errorDescription: String? {
            "The App Group \(appGroupID) is unavailable. Check that both targets are signed with it."
        }
    }

    /// Returns `nil` when nothing has been published yet.
    static func load() throws -> ChronoDocument? {
        let url = try fileURL()
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return try JSONDecoder().decode(ChronoDocument.self, from: Data(contentsOf: url))
    }

    static func save(_ document: ChronoDocument) throws {
        try JSONEncoder().encode(document).write(to: fileURL(), options: .atomic)
    }

    private static func fileURL() throws -> URL {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            throw StoreError.missingAppGroup
        }
        return container.appendingPathComponent("published-widget.json")
    }
}
