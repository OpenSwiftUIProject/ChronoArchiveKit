import Foundation

// MARK: - ChronoVariableAction

/// A widget tap that adds `delta` to one of a document's ``ChronoDocument/variables``.
///
/// Widgets can only open URLs, so the action travels as `<scheme>://mutate?widgetId=…&key=…&delta=…`.
/// Build the link with ``urlString(scheme:)`` and decode it in the host app with ``init(url:)``:
///
///     .onOpenURL { url in
///         guard let action = ChronoVariableAction(url: url) else { return }
///         action.apply(to: &document)
///     }
public struct ChronoVariableAction: Sendable, Equatable {
    public var documentID: String?
    public var key: String
    public var delta: Int

    public init(documentID: String? = nil, key: String, delta: Int = 1) {
        self.documentID = documentID
        self.key = key
        self.delta = delta
    }

    /// Decodes an action URL, returning `nil` when `url` is not a variable action.
    public init?(url: URL) {
        guard url.host == Self.host,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else {
            return nil
        }
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value
        }
        guard let key = value("key"), !key.isEmpty else {
            return nil
        }
        self.init(documentID: value("widgetId"), key: key, delta: value("delta").flatMap(Int.init) ?? 1)
    }

    public func urlString(scheme: String) -> String {
        var components = URLComponents()
        components.scheme = scheme
        components.host = Self.host
        components.queryItems = [
            documentID.map { URLQueryItem(name: "widgetId", value: $0) },
            URLQueryItem(name: "key", value: key),
            URLQueryItem(name: "delta", value: String(delta)),
        ].compactMap { $0 }
        return components.string ?? "\(scheme)://\(Self.host)"
    }

    /// Applies the action, returning `false` when it targets a different document.
    @discardableResult
    public func apply(to document: inout ChronoDocument) -> Bool {
        guard documentID == nil || documentID == document.id else {
            return false
        }
        document.variables[key, default: 0] += delta
        return true
    }

    private static let host = "mutate"
}
