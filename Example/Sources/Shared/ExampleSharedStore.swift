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

    static func save(_ document: ChronoDocument, for slot: ExampleWidgetSlot) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(document)
        try data.write(to: fileURL(for: slot), options: .atomic)
    }

    static func load(forKind kind: String?) -> ChronoDocument {
        let slot = kind.flatMap(ExampleWidgetSlot.init(rawValue:)) ?? .active
        if let data = try? Data(contentsOf: fileURL(for: slot)),
           let doc = try? JSONDecoder().decode(ChronoDocument.self, from: data) {
            return doc
        }
        return slot == .slot1
            ? ChronoFXPresets.liquidMetaball().document
            : ChronoFXPresets.vinylSpinAndAura().document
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

        var updated: ChronoDocument?
        for slot in ExampleWidgetSlot.allCases {
            var doc = load(forKind: slot.rawValue)
            if targetID == nil || doc.id == targetID {
                doc.variables[key, default: 1] += delta
                try? save(doc, for: slot)
                if slot == .active {
                    updated = doc
                }
            }
        }
        return updated
    }
}
