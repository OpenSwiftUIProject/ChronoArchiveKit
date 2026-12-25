import ChronoArchiveKit
import Foundation

// MARK: - ExampleWidgetSlot

enum ExampleWidgetSlot: String, CaseIterable, Identifiable, Sendable {
    case active = "org.openswiftuiproject.openswiftui.chronoarchivekit.example.active"
    case slot1 = "org.openswiftuiproject.openswiftui.chronoarchivekit.example.slot1"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .active: return "Chrono Active FX"
        case .slot1: return "Chrono Pinned Slot"
        }
    }
}

// MARK: - ExampleSharedStore

enum ExampleSharedStore {
    static let appGroupID = "group.org.openswiftuiproject.openswiftui.chronoarchivekit.example"

    private static var containerURL: URL {
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return groupURL
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func fileURL(for slot: ExampleWidgetSlot) -> URL {
        containerURL.appendingPathComponent("\(slot.rawValue).json")
    }

    static func save(
        _ document: ChronoDocument,
        for slot: ExampleWidgetSlot,
        mergingChangesSince original: ChronoDocument? = nil
    ) throws -> ChronoDocument {
        var merged = document
        try writeDocument(for: slot) { url in
            if let original, original.id == document.id {
                let current = try readDocument(at: url, for: slot)
                if current.id == original.id {
                    // Preserve widget updates to variables the user left untouched in the editor.
                    for (key, value) in current.variables where document.variables[key] == original.variables[key] {
                        merged.variables[key] = value
                    }
                }
            }
            return merged
        }
        return merged
    }

    private static func writeDocument(for slot: ExampleWidgetSlot, changes: (URL) throws -> ChronoDocument?) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: fileURL(for: slot), options: .forReplacing, error: &coordinationError) { url in
            do {
                guard let document = try changes(url) else { return }
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                try encoder.encode(document).write(to: url, options: .atomic)
            } catch {
                writeError = error
            }
        }
        if let error = writeError ?? coordinationError {
            throw error
        }
    }

    static func load(forKind kind: String?) -> ChronoDocument {
        let slot = kind.flatMap(ExampleWidgetSlot.init(rawValue:)) ?? .active
        let url = fileURL(for: slot)
        var loaded: ChronoDocument?
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
            loaded = try? readDocument(at: coordinatedURL, for: slot)
        }
        return loaded ?? defaultDocument(for: slot)
    }

    private static func readDocument(at url: URL, for slot: ExampleWidgetSlot) throws -> ChronoDocument {
        do {
            return try JSONDecoder().decode(ChronoDocument.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return defaultDocument(for: slot)
        }
    }

    private static func defaultDocument(for slot: ExampleWidgetSlot) -> ChronoDocument {
        slot == .slot1
            ? ChronoFXPresets.liquidMetaball().document
            : ChronoFXPresets.interactivePressDeck().document
    }

    @discardableResult
    static func mutateVariable(key: String, delta: Int, widgetID: String?) throws -> ChronoDocument? {
        var updated: ChronoDocument?
        for slot in ExampleWidgetSlot.allCases {
            try writeDocument(for: slot) { url in
                var document = try readDocument(at: url, for: slot)
                guard widgetID == nil || document.id == widgetID else { return nil }
                document.variables[key, default: key == "count" ? 0 : 1] += delta
                if slot == .active {
                    updated = document
                }
                return document
            }
        }
        return updated
    }

    @discardableResult
    static func handleActionURL(_ url: URL) -> ChronoDocument? {
        guard url.scheme == "chronoarchive",
              url.host == "mutate",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let key = comps.queryItems?.first(where: { $0.name == "key" })?.value
        else {
            return nil
        }
        let delta = comps.queryItems?.first(where: { $0.name == "delta" })?.value.flatMap(Int.init) ?? 1
        let targetID = comps.queryItems?.first(where: { $0.name == "widgetId" })?.value
        return try? mutateVariable(key: key, delta: delta, widgetID: targetID)
    }
}
