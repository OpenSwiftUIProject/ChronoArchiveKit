#if canImport(WidgetKit) && canImport(SwiftUI)
import SwiftUI
import WidgetKit

// MARK: - ChronoShellTimelineEntry & ChronoShellTimelineProvider

/// Minimal timeline entry used by `ChronoShellTimelineProvider` to emit a near-zero-memory template header for `ChronoArchiveExtensionRuntime`.
public struct ChronoShellTimelineEntry: TimelineEntry, Sendable {
    public let date: Date

    public init(date: Date = Date()) {
        self.date = date
    }
}

/// Minimal `TimelineProvider` emitting a single shell entry so `WidgetKit` populates authentic host environment axes
/// (`widgetMetrics`, `colorScheme`, `widgetRenderScheme`, `CHSWidget`) with minimal `ViewGraph` memory overhead.
public struct ChronoShellTimelineProvider: TimelineProvider {
    public var reloadInterval: TimeInterval

    public init(reloadInterval: TimeInterval = 900) {
        self.reloadInterval = reloadInterval
    }

    public func placeholder(in context: Context) -> ChronoShellTimelineEntry {
        ChronoShellTimelineEntry()
    }

    public func getSnapshot(in context: Context, completion: @escaping (ChronoShellTimelineEntry) -> Void) {
        completion(ChronoShellTimelineEntry())
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<ChronoShellTimelineEntry>) -> Void) {
        let now = Date()
        let next = now.addingTimeInterval(max(60, reloadInterval))
        completion(Timeline(entries: [ChronoShellTimelineEntry(date: now)], policy: .after(next)))
    }
}

// MARK: - ChronoShellWidgetConfiguration

/// Helper that creates a zero-layout `StaticConfiguration` shell ready to be populated by `ChronoArchiveExtensionRuntime`.
@MainActor
public func makeChronoShellWidgetConfiguration(
    kind: String,
    displayName: LocalizedStringKey,
    description: LocalizedStringKey,
    families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge],
    reloadInterval: TimeInterval = 900
) -> some WidgetConfiguration {
    StaticConfiguration(
        kind: kind,
        provider: ChronoShellTimelineProvider(reloadInterval: reloadInterval)
    ) { _ in
        Color.clear
            .containerBackground(.clear, for: .widget)
    }
    .configurationDisplayName(displayName)
    .description(description)
    .contentMarginsDisabled()
    .supportedFamilies(families)
}
#endif
