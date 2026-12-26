@_exported import ChronoArchiveKit
import Foundation

// MARK: - ChronoSample

/// A ready-to-compile widget document, paired with a description of the archive effect it demonstrates.
///
/// Each sample keeps to one effect and reads like a real widget. Technical notes belong in ``technique``
/// and ``summary``, never in the widget's own copy.
public struct ChronoSample: Identifiable, Sendable {
    public var id: String { document.id }
    public var name: String { document.title }
    public var technique: String
    public var summary: String
    public var document: ChronoDocument

    /// All samples. `urlScheme` must be registered by the host app for taps to reach it.
    public static func all(urlScheme: String = "chronoarchive") -> [ChronoSample] {
        [
            nowPlaying(urlScheme: urlScheme),
            hydration(urlScheme: urlScheme),
            goldenHour(urlScheme: urlScheme),
            boardingPass(urlScheme: urlScheme),
        ]
    }
}
