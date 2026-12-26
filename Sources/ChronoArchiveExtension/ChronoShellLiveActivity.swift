#if canImport(ActivityKit) && canImport(WidgetKit) && canImport(SwiftUI) && os(iOS)
import ActivityKit
import ChronoArchiveKit
import CoreGraphics
import Foundation
import SwiftUI
import WidgetKit

// MARK: - ChronoCapturedActivitySnapshot

/// Snapshot of the `ActivityAttributes` and `ContentState` observed during shell `ActivityConfiguration` archival.
@available(iOS 16.2, *)
public struct ChronoCapturedActivitySnapshot<Attributes: ActivityAttributes>: Sendable
where Attributes: Sendable, Attributes.ContentState: Sendable {
    public let activityID: String
    public let attributes: Attributes
    public let contentState: Attributes.ContentState
    public let isStale: Bool

    public init(
        activityID: String,
        attributes: Attributes,
        contentState: Attributes.ContentState,
        isStale: Bool
    ) {
        self.activityID = activityID
        self.attributes = attributes
        self.contentState = contentState
        self.isStale = isStale
    }
}

@available(iOS 16.2, *)
extension ChronoLiveActivityRequestContext {
    /// Looks up the typed `ActivityAttributes` and `ContentState` captured by `makeChronoShellLiveActivityConfiguration` for this request's `activityID`.
    public func activitySnapshot<Attributes: ActivityAttributes>(
        of type: Attributes.Type = Attributes.self
    ) -> ChronoCapturedActivitySnapshot<Attributes>?
    where Attributes: Sendable, Attributes.ContentState: Sendable {
        ChronoActivitySnapshotStore.shared.lookup(activityID: activityID, as: type)
    }
}

// MARK: - ChronoLiveActivityShellLayout

/// Point dimensions and Dynamic Island metadata reserved by `makeChronoShellLiveActivityConfiguration` so `WidgetKit`
/// records exact surface bounds into `CompositeViewStates.Metadata` before `ChronoArchiveExtensionRuntime` compiles the archive.
@available(iOS 16.2, *)
public struct ChronoLiveActivityShellLayout: Sendable, Equatable {
    public var bannerHeight: CGFloat
    public var expandedBottomHeight: CGFloat
    public var compactLeadingWidth: CGFloat
    public var compactTrailingWidth: CGFloat
    public var minimalWidth: CGFloat
    public var compactHeight: CGFloat
    public var widgetURL: URL?

    public init(
        bannerHeight: CGFloat = 144,
        expandedBottomHeight: CGFloat = 88,
        compactLeadingWidth: CGFloat = 64,
        compactTrailingWidth: CGFloat = 56,
        minimalWidth: CGFloat = 36,
        compactHeight: CGFloat = 36.666666666666664,
        widgetURL: URL? = nil
    ) {
        self.bannerHeight = bannerHeight
        self.expandedBottomHeight = expandedBottomHeight
        self.compactLeadingWidth = compactLeadingWidth
        self.compactTrailingWidth = compactTrailingWidth
        self.minimalWidth = minimalWidth
        self.compactHeight = compactHeight
        self.widgetURL = widgetURL
    }

    /// Derives shell layout bounds directly from a `ChronoDocument`'s configured Live Activity surface sizes.
    public init(matching document: ChronoDocument) {
        let bannerSize = document.preferredPointSize(for: .lockScreenBanner)
        let expandedSize = document.preferredPointSize(for: .dynamicIslandExpanded)
        let leadingSize = document.preferredPointSize(for: .dynamicIslandCompactLeading)
        let trailingSize = document.preferredPointSize(for: .dynamicIslandCompactTrailing)
        let minimalSize = document.preferredPointSize(for: .dynamicIslandMinimal)
        let rawURL = (document.liveActivity?.activityURL ?? document.defaultURL)
            .replacingOccurrences(of: "{{id}}", with: document.id)

        self.init(
            bannerHeight: bannerSize.height,
            expandedBottomHeight: max(48, expandedSize.height - 60),
            compactLeadingWidth: leadingSize.width,
            compactTrailingWidth: trailingSize.width,
            minimalWidth: minimalSize.width,
            compactHeight: leadingSize.height,
            widgetURL: URL(string: rawURL)
        )
    }
}

// MARK: - makeChronoShellLiveActivityConfiguration

/// Creates a near-zero-memory `ActivityConfiguration` shell that populates authentic Lock Screen and Dynamic Island
/// `CompositeViewStates.Metadata` (plus optional seeded `ChronoIntentSeedButton` App Intents) for `ChronoArchiveExtensionRuntime`.
@available(iOS 18.0, *)
@MainActor
public func makeChronoShellLiveActivityConfiguration<Attributes: ActivityAttributes, TemplateControls: View>(
    for attributesType: Attributes.Type = Attributes.self,
    layout fixedLayout: ChronoLiveActivityShellLayout,
    @ViewBuilder templateControls: @escaping () -> TemplateControls = { EmptyView() }
) -> some WidgetConfiguration
where Attributes: Sendable, Attributes.ContentState: Sendable {
    makeChronoShellLiveActivityConfiguration(
        for: attributesType,
        layout: { _ in fixedLayout },
        templateControls: templateControls
    )
}

/// Creates a near-zero-memory `ActivityConfiguration` shell that populates authentic Lock Screen and Dynamic Island
/// `CompositeViewStates.Metadata` (plus optional seeded `ChronoIntentSeedButton` App Intents) for `ChronoArchiveExtensionRuntime`.
@available(iOS 18.0, *)
@MainActor
public func makeChronoShellLiveActivityConfiguration<Attributes: ActivityAttributes, TemplateControls: View>(
    for attributesType: Attributes.Type = Attributes.self,
    layout: @escaping (ActivityViewContext<Attributes>) -> ChronoLiveActivityShellLayout = { _ in .init() },
    @ViewBuilder templateControls: @escaping () -> TemplateControls = { EmptyView() }
) -> some WidgetConfiguration
where Attributes: Sendable, Attributes.ContentState: Sendable {
    ActivityConfiguration(for: attributesType) { context in
        let resolvedLayout = layout(context)
        let _ = ChronoActivitySnapshotStore.shared.record(
            ChronoCapturedActivitySnapshot(
                activityID: context.activityID,
                attributes: context.attributes,
                contentState: context.state,
                isStale: context.isStale
            )
        )
        ShellActivityBannerView(bannerHeight: resolvedLayout.bannerHeight) {
            templateControls()
        }
        .activityBackgroundTint(.clear)
        .widgetURL(resolvedLayout.widgetURL)
    } dynamicIsland: { context in
        let resolvedLayout = layout(context)
        let _ = ChronoActivitySnapshotStore.shared.record(
            ChronoCapturedActivitySnapshot(
                activityID: context.activityID,
                attributes: context.attributes,
                contentState: context.state,
                isStale: context.isStale
            )
        )
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                Color.clear.frame(width: 96, height: 32)
            }
            DynamicIslandExpandedRegion(.trailing) {
                Color.clear.frame(width: 96, height: 32)
            }
            DynamicIslandExpandedRegion(.bottom) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: resolvedLayout.expandedBottomHeight)
            }
        } compactLeading: {
            Color.clear.frame(width: resolvedLayout.compactLeadingWidth, height: resolvedLayout.compactHeight)
        } compactTrailing: {
            Color.clear.frame(width: resolvedLayout.compactTrailingWidth, height: resolvedLayout.compactHeight)
        } minimal: {
            Color.clear.frame(width: resolvedLayout.minimalWidth, height: resolvedLayout.compactHeight)
        }
        .widgetURL(resolvedLayout.widgetURL)
    }
    .supplementalActivityFamilies([.small])
}

@available(iOS 18.0, *)
private struct ShellActivityBannerView<Controls: View>: View {
    var bannerHeight: CGFloat
    @ViewBuilder var controls: () -> Controls
    @Environment(\.activityFamily) private var activityFamily

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: activityFamily == .small ? 74 : bannerHeight)
            .overlay { controls() }
    }
}

// MARK: - Thread-Safe Bounded Context Cache

private final class ChronoActivitySnapshotStore: @unchecked Sendable {
    static let shared = ChronoActivitySnapshotStore()

    private let lock = NSLock()
    private var order: [String] = []
    private var storage: [String: any Sendable] = [:]
    private let capacity = 32

    @available(iOS 16.2, *)
    func record<Attributes: ActivityAttributes>(_ snapshot: ChronoCapturedActivitySnapshot<Attributes>)
    where Attributes: Sendable, Attributes.ContentState: Sendable {
        lock.lock()
        defer { lock.unlock() }
        let key = "\(String(reflecting: Attributes.self))::\(snapshot.activityID)"
        if storage[key] == nil {
            order.append(key)
            if order.count > capacity, let oldest = order.first {
                order.removeFirst()
                storage.removeValue(forKey: oldest)
            }
        }
        storage[key] = snapshot
    }

    @available(iOS 16.2, *)
    func lookup<Attributes: ActivityAttributes>(
        activityID: String?,
        as type: Attributes.Type
    ) -> ChronoCapturedActivitySnapshot<Attributes>?
    where Attributes: Sendable, Attributes.ContentState: Sendable {
        lock.lock()
        defer { lock.unlock() }
        if let activityID {
            let exactKey = "\(String(reflecting: Attributes.self))::\(activityID)"
            if let hit = storage[exactKey] as? ChronoCapturedActivitySnapshot<Attributes> {
                return hit
            }
        }
        let prefix = "\(String(reflecting: Attributes.self))::"
        for key in order.reversed() where key.hasPrefix(prefix) {
            if let hit = storage[key] as? ChronoCapturedActivitySnapshot<Attributes> {
                return hit
            }
        }
        return nil
    }
}
#endif
