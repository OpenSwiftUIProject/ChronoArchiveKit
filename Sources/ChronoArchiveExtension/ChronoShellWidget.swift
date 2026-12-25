#if canImport(WidgetKit) && canImport(SwiftUI)
#if canImport(AppIntents)
import AppIntents
#endif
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

#if canImport(AppIntents)
/// Minimal non-empty `Button(intent:)` placed inside `templateControls` so `WidgetKit` emits an authentic
/// `SwiftUI.ArchivableButtonAppIntentModifier` payload into the shell archive for `ChronoArchiveCompiler` to reuse.
@available(iOS 17.0, macOS 14.0, visionOS 1.0, *)
public struct ChronoIntentSeedButton<Intent: AppIntent>: View {
    public var intent: Intent

    public init(intent: Intent) {
        self.intent = intent
    }

    public var body: some View {
        Button(intent: intent) {
            Color.white.opacity(0.01)
                .frame(width: 1, height: 1)
        }
        .buttonStyle(.plain)
    }
}
#endif

// MARK: - ChronoShellWidgetConfiguration

/// Embeds optional template controls so WidgetKit archives their native App Intent payloads.
@MainActor
public func makeChronoShellWidgetConfiguration<TemplateControls: View>(
    kind: String,
    displayName: LocalizedStringKey,
    description: LocalizedStringKey,
    families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge],
    reloadInterval: TimeInterval = 900,
    @ViewBuilder templateControls: @escaping () -> TemplateControls = { EmptyView() }
) -> some WidgetConfiguration {
    StaticConfiguration(
        kind: kind,
        provider: ChronoShellTimelineProvider(reloadInterval: reloadInterval)
    ) { _ in
        Color.clear
            .overlay { templateControls() }
            .containerBackground(.clear, for: .widget)
    }
    .configurationDisplayName(displayName)
    .description(description)
    .contentMarginsDisabled()
    .supportedFamilies(families)
}
#endif
