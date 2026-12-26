#if CHRONOARCHIVEKIT_OPENSWIFTUI && canImport(OpenSwiftUI)
import ChronoArchiveCore
import CoreGraphics
import Foundation
@_spi(Private) import OpenSwiftUI

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

#if canImport(SwiftUI)
import SwiftUI
#endif

// MARK: - ChronoOpenSwiftUIPlayer

/// Bridges `.chrono-timeline` (`0xD1561A71`) archives and `ChronoDocument` models directly into
/// `OpenSwiftUI`'s native `_ArchivedViewStates` and `DisplayList` rendering pipeline (enabled via the `OpenSwiftUI` package trait).
@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
public enum ChronoOpenSwiftUIPlayer {
    public struct StateDiagnostics: Sendable, Equatable {
        public var stateIndex: Int
        public var size: CGSize
        public var containsInteractiveControls: Bool
        public var containsPrivacySensitive: Bool
        public var containsForegroundLayers: Bool
        public var maxAnimationDuration: Double
    }

    /// Registers compatibility decoders for cross-module `WidgetKit.*` and unknown system archivable modifiers/views
    /// using `OpenSwiftUI`'s public `_ArchivableView` / `_ArchivableViewModifier` SPI.
    public static func registerCompatibilityDecodersIfNeeded() {
        CompatRegistry.registerIfNeeded()
    }

    /// Rewrites `SwiftUI.*` and `WidgetKit.*` factory IDs inside `archiveData` so stock `OpenSwiftUI._ArchivedViewStates`
    /// decodes all hosted modifiers and views cleanly without custom `OpenSwiftUI` patches.
    public static func normalizeArchiveData(_ archiveData: Data) throws -> Data {
        registerCompatibilityDecodersIfNeeded()
        return try ChronoArchiveFactoryNormalizer.rewriteFactoryIdentifiers(in: archiveData) { rawID, role in
            CompatRegistry.mapFactoryID(rawID, role: role)
        }
    }

    /// Inspects every state in `archiveData` through `OpenSwiftUI._ArchivedViewStates(data:)`.
    @MainActor
    public static func inspectStates(in archiveData: Data) throws -> [StateDiagnostics] {
        let normalized = try normalizeArchiveData(archiveData)
        let reader = try ChronoArchiveReader(data: normalized)
        let meta = try reader.decodeMetadata()
        let states = try _ArchivedViewStates(data: normalized, delegate: FallbackImageDelegate())

        var results: [StateDiagnostics] = []
        results.reserveCapacity(states.count)
        for index in 0..<states.count {
            let view = try states.state(at: index)
            let stateAtt = meta.stateAttachments[index]
            let stateBytes = try reader.attachmentData(at: stateAtt)
            let resolvedSize = ChronoProtobufReader.decodeStateSize(from: stateBytes) ?? CGSize(width: 338, height: 158)
            results.append(StateDiagnostics(
                stateIndex: index,
                size: resolvedSize,
                containsInteractiveControls: view.containsInteractiveControls,
                containsPrivacySensitive: view.containsPrivacySensitive,
                containsForegroundLayers: view.containsForegroundLayers,
                maxAnimationDuration: view.maxAnimationDuration
            ))
        }
        return results
    }

    /// Renders a static bitmap snapshot of `stateIndex` from `archiveData` using `OpenSwiftUI.ImageRenderer`.
    @MainActor
    public static func renderCGImage(
        from archiveData: Data,
        stateIndex: Int = 0,
        targetSize: CGSize? = nil,
        isDarkAppearance: Bool = false,
        scale: CGFloat = 2.0
    ) throws -> CGImage {
        let normalized = try normalizeArchiveData(archiveData)
        let reader = try ChronoArchiveReader(data: normalized)
        let meta = try reader.decodeMetadata()
        let states = try _ArchivedViewStates(data: normalized, delegate: FallbackImageDelegate())
        guard stateIndex >= 0, stateIndex < states.count else {
            throw ChronoArchiveError.attachmentOutOfBounds(index: stateIndex, offset: 0, size: states.count)
        }

        let archivedView = try states.state(at: stateIndex)
        let resolvedSize: CGSize
        if let targetSize {
            resolvedSize = targetSize
        } else {
            let stateBytes = try reader.attachmentData(at: meta.stateAttachments[stateIndex])
            resolvedSize = ChronoProtobufReader.decodeStateSize(from: stateBytes) ?? CGSize(width: 338, height: 158)
        }

        let content = HostedArchivedRootView(
            archivedView: archivedView,
            size: resolvedSize,
            isDarkAppearance: isDarkAppearance
        )
        let renderer = OpenSwiftUI.ImageRenderer(content: content)
        renderer.proposedSize = OpenSwiftUI.ProposedViewSize(width: resolvedSize.width, height: resolvedSize.height)
        renderer.scale = max(1.0, scale)

        guard let cgImage = renderer.cgImage else {
            throw ChronoArchiveError.rasterizationFailed("OpenSwiftUI.ImageRenderer returned nil CGImage for state #\(stateIndex).")
        }
        return cgImage
    }
}

// MARK: - Live 1:1 OpenSwiftUI Hosting View Wrapper for SwiftUI Apps

#if canImport(SwiftUI) && canImport(AppKit) && !targetEnvironment(macCatalyst)
/// Embeds a live `OpenSwiftUI.NSHostingView` playing back a compiled `.chrono-timeline` archive (or `ChronoDocument`)
/// with real CoreAnimation `EffectAnimator` loops, `CAFilter` passes, and `CABackdropLayer` materials.
@available(macOS 15.0, *)
public struct ChronoOpenSwiftUIPreviewView: SwiftUI.NSViewRepresentable {
    public var archiveData: Data
    public var stateIndex: Int
    public var targetSize: CGSize?
    public var isDarkAppearance: Bool

    public init(
        archiveData: Data,
        stateIndex: Int = 0,
        targetSize: CGSize? = nil,
        isDarkAppearance: Bool = true
    ) {
        self.archiveData = archiveData
        self.stateIndex = stateIndex
        self.targetSize = targetSize
        self.isDarkAppearance = isDarkAppearance
    }

    public init(
        document: ChronoDocument,
        family: ChronoWidgetFamily = .systemMedium,
        isDarkAppearance: Bool = true
    ) throws {
        let report = try ChronoArchiveCompiler.compile(
            document: document,
            request: .init(targetSize: family.defaultPointSize, family: family)
        )
        self.init(
            archiveData: report.archiveData,
            stateIndex: isDarkAppearance && report.stateCount > 1 ? 1 : 0,
            targetSize: family.defaultPointSize,
            isDarkAppearance: isDarkAppearance
        )
    }

    public init(
        document: ChronoDocument,
        liveActivitySurface: ChronoLiveActivitySurface,
        isDarkAppearance: Bool = true
    ) throws {
        let archivedFamily = (liveActivitySurface == .supplementalSmall) ? 0 : 1
        let needsIsland = liveActivitySurface.isDynamicIsland
        let report = try ChronoArchiveCompiler.compileLiveActivity(
            document: document,
            request: .init(archivedFamily: archivedFamily, hasDynamicIsland: needsIsland)
        )
        let stateIdx: Int
        if let slot = liveActivitySurface.jindoSlotIndex {
            stateIdx = 2 + slot
        } else {
            stateIdx = (isDarkAppearance && report.stateCount > 1) ? 1 : 0
        }
        let effectiveDark = liveActivitySurface.isDynamicIsland ? true : isDarkAppearance
        self.init(
            archiveData: report.archiveData,
            stateIndex: stateIdx,
            targetSize: report.surfaceSizes[liveActivitySurface],
            isDarkAppearance: effectiveDark
        )
    }

    public func makeNSView(context: Context) -> NSView {
        let container = LiveOpenSwiftUIHostNSView()
        container.apply(
            archiveData: archiveData,
            stateIndex: stateIndex,
            targetSize: targetSize,
            isDarkAppearance: isDarkAppearance
        )
        return container
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        guard let container = nsView as? LiveOpenSwiftUIHostNSView else { return }
        container.apply(
            archiveData: archiveData,
            stateIndex: stateIndex,
            targetSize: targetSize,
            isDarkAppearance: isDarkAppearance
        )
    }
}

@available(macOS 15.0, *)
@MainActor
private final class LiveOpenSwiftUIHostNSView: NSView {
    private var hostingView: OpenSwiftUI.NSHostingView<HostedArchivedRootView>?
    private var lastData: Data?
    private var lastStateIndex: Int?
    private var lastDark: Bool?

    func apply(
        archiveData: Data,
        stateIndex: Int,
        targetSize: CGSize?,
        isDarkAppearance: Bool
    ) {
        if lastData == archiveData, lastStateIndex == stateIndex, lastDark == isDarkAppearance {
            return
        }
        lastData = archiveData
        lastStateIndex = stateIndex
        lastDark = isDarkAppearance

        guard let normalized = try? ChronoOpenSwiftUIPlayer.normalizeArchiveData(archiveData),
              let reader = try? ChronoArchiveReader(data: normalized),
              let meta = try? reader.decodeMetadata(),
              let states = try? _ArchivedViewStates(data: normalized, delegate: FallbackImageDelegate()),
              states.count > 0
        else {
            return
        }

        let clampedIdx = max(0, min(stateIndex, states.count - 1))
        let archivedView = (try? states.state(at: clampedIdx)) ?? _ArchivedView()
        let size: CGSize
        if let targetSize {
            size = targetSize
        } else if let stateBytes = try? reader.attachmentData(at: meta.stateAttachments[clampedIdx]),
                  let parsed = ChronoProtobufReader.decodeStateSize(from: stateBytes) {
            size = parsed
        } else {
            size = CGSize(width: 338, height: 158)
        }

        let root = HostedArchivedRootView(
            archivedView: archivedView,
            size: size,
            isDarkAppearance: isDarkAppearance
        )
        appearance = NSAppearance(named: isDarkAppearance ? .darkAqua : .aqua)

        if let hostingView {
            hostingView.rootView = root
        } else {
            let hv = OpenSwiftUI.NSHostingView(rootView: root)
            hv.sizingOptions = []
            hv.translatesAutoresizingMaskIntoConstraints = false
            addSubview(hv)
            NSLayoutConstraint.activate([
                hv.leadingAnchor.constraint(equalTo: leadingAnchor),
                hv.trailingAnchor.constraint(equalTo: trailingAnchor),
                hv.topAnchor.constraint(equalTo: topAnchor),
                hv.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            hostingView = hv
        }
    }
}
#elseif canImport(SwiftUI) && canImport(UIKit)
/// Embeds a live `OpenSwiftUI._UIHostingView` playing back a compiled `.chrono-timeline` archive (or `ChronoDocument`)
/// with real CoreAnimation `EffectAnimator` loops, `CAFilter` passes, and `CABackdropLayer` materials.
@available(iOS 18.0, visionOS 2.0, *)
public struct ChronoOpenSwiftUIPreviewView: SwiftUI.UIViewRepresentable {
    public var archiveData: Data
    public var stateIndex: Int
    public var targetSize: CGSize?
    public var isDarkAppearance: Bool

    public init(
        archiveData: Data,
        stateIndex: Int = 0,
        targetSize: CGSize? = nil,
        isDarkAppearance: Bool = true
    ) {
        self.archiveData = archiveData
        self.stateIndex = stateIndex
        self.targetSize = targetSize
        self.isDarkAppearance = isDarkAppearance
    }

    public init(
        document: ChronoDocument,
        family: ChronoWidgetFamily = .systemMedium,
        isDarkAppearance: Bool = true
    ) throws {
        let report = try ChronoArchiveCompiler.compile(
            document: document,
            request: .init(targetSize: family.defaultPointSize, family: family)
        )
        self.init(
            archiveData: report.archiveData,
            stateIndex: isDarkAppearance && report.stateCount > 1 ? 1 : 0,
            targetSize: family.defaultPointSize,
            isDarkAppearance: isDarkAppearance
        )
    }

    public init(
        document: ChronoDocument,
        liveActivitySurface: ChronoLiveActivitySurface,
        isDarkAppearance: Bool = true
    ) throws {
        let archivedFamily = (liveActivitySurface == .supplementalSmall) ? 0 : 1
        let needsIsland = liveActivitySurface.isDynamicIsland
        let report = try ChronoArchiveCompiler.compileLiveActivity(
            document: document,
            request: .init(archivedFamily: archivedFamily, hasDynamicIsland: needsIsland)
        )
        let stateIdx: Int
        if let slot = liveActivitySurface.jindoSlotIndex {
            stateIdx = 2 + slot
        } else {
            stateIdx = (isDarkAppearance && report.stateCount > 1) ? 1 : 0
        }
        let effectiveDark = liveActivitySurface.isDynamicIsland ? true : isDarkAppearance
        self.init(
            archiveData: report.archiveData,
            stateIndex: stateIdx,
            targetSize: report.surfaceSizes[liveActivitySurface],
            isDarkAppearance: effectiveDark
        )
    }

    public func makeUIView(context: Context) -> UIView {
        let view = LiveOpenSwiftUIHostUIView()
        view.apply(
            archiveData: archiveData,
            stateIndex: stateIndex,
            targetSize: targetSize,
            isDarkAppearance: isDarkAppearance
        )
        return view
    }

    public func updateUIView(_ uiView: UIView, context: Context) {
        guard let view = uiView as? LiveOpenSwiftUIHostUIView else { return }
        view.apply(
            archiveData: archiveData,
            stateIndex: stateIndex,
            targetSize: targetSize,
            isDarkAppearance: isDarkAppearance
        )
    }
}

@available(iOS 18.0, visionOS 2.0, *)
@MainActor
private final class LiveOpenSwiftUIHostUIView: UIView {
    private var hostingController: OpenSwiftUI.UIHostingController<HostedArchivedRootView>?
    private var lastData: Data?
    private var lastStateIndex: Int?
    private var lastDark: Bool?

    func apply(
        archiveData: Data,
        stateIndex: Int,
        targetSize: CGSize?,
        isDarkAppearance: Bool
    ) {
        if lastData == archiveData, lastStateIndex == stateIndex, lastDark == isDarkAppearance {
            return
        }
        lastData = archiveData
        lastStateIndex = stateIndex
        lastDark = isDarkAppearance

        guard let normalized = try? ChronoOpenSwiftUIPlayer.normalizeArchiveData(archiveData),
              let reader = try? ChronoArchiveReader(data: normalized),
              let meta = try? reader.decodeMetadata(),
              let states = try? _ArchivedViewStates(data: normalized, delegate: FallbackImageDelegate()),
              states.count > 0
        else {
            return
        }

        let clampedIdx = max(0, min(stateIndex, states.count - 1))
        let archivedView = (try? states.state(at: clampedIdx)) ?? _ArchivedView()
        let size: CGSize
        if let targetSize {
            size = targetSize
        } else if let stateBytes = try? reader.attachmentData(at: meta.stateAttachments[clampedIdx]),
                  let parsed = ChronoProtobufReader.decodeStateSize(from: stateBytes) {
            size = parsed
        } else {
            size = CGSize(width: 338, height: 158)
        }

        let root = HostedArchivedRootView(
            archivedView: archivedView,
            size: size,
            isDarkAppearance: isDarkAppearance
        )
        overrideUserInterfaceStyle = isDarkAppearance ? .dark : .light

        if let hostingController {
            hostingController.rootView = root
        } else {
            let hc = OpenSwiftUI.UIHostingController(rootView: root)
            hc.view.backgroundColor = .clear
            hc.view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(hc.view)
            NSLayoutConstraint.activate([
                hc.view.leadingAnchor.constraint(equalTo: leadingAnchor),
                hc.view.trailingAnchor.constraint(equalTo: trailingAnchor),
                hc.view.topAnchor.constraint(equalTo: topAnchor),
                hc.view.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            hostingController = hc
        }
    }
}
#endif

// MARK: - Internal OpenSwiftUI Compatibility Views & Registry

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private struct HostedArchivedRootView: OpenSwiftUI.View {
    var archivedView: _ArchivedView
    var size: CGSize
    var isDarkAppearance: Bool

    var body: some OpenSwiftUI.View {
        archivedView
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, isDarkAppearance ? .dark : .light)
    }
}

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private struct FallbackImageDelegate: ArchivedViewDelegate {
    mutating func resolveImage(uuid: UUID) throws -> OpenSwiftUI.Image.ResolvedUUID {
        let space = CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let img = ctx.makeImage() {
            return .init(cgImage: img, scale: 1, orientation: .up)
        }
        throw ChronoArchiveError.rasterizationFailed("Unable to synthesize fallback UUID image.")
    }
}

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private enum CompatRegistry {
    nonisolated(unsafe) private static var isRegistered = false
    private static let lock = NSLock()

    static let widgetURLModifierID = _typeName(CompatWidgetURLModifier.self)
    static let passthroughModifierID = _typeName(CompatPassthroughModifier.self)
    static let accessoryBackgroundViewID = _typeName(CompatAccessoryBackgroundView.self)

    static func registerIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !isRegistered else { return }
        isRegistered = true

        CompatWidgetURLModifier.registerDecoder()
        CompatPassthroughModifier.registerDecoder()
        CompatAccessoryBackgroundView.registerDecoder()
    }

    static func mapFactoryID(_ rawID: String, role: ChronoArchiveFactoryNormalizer.FactoryRole) -> String {
        if rawID.hasPrefix("OpenSwiftUI.") || rawID.hasPrefix("OpenSwiftUICore.") {
            return rawID
        }
        if rawID.hasPrefix("SwiftUI.") {
            let suffix = String(rawID.dropFirst("SwiftUI.".count))
            if ChronoArchiveFactoryNormalizer.openSwiftUIStandardTypeNames.contains(suffix) || suffix.hasPrefix("TimelineProgressView<") {
                return "OpenSwiftUI." + suffix
            }
        }
        if rawID == "WidgetKit.WidgetURLModifier" {
            return widgetURLModifierID
        }
        switch role {
        case .contentView:
            return accessoryBackgroundViewID
        case .effectModifier:
            return passthroughModifierID
        }
    }
}

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private struct CompatWidgetURLModifier: OpenSwiftUI._ArchivableViewModifier {
    var url: URL?

    private enum CodingKeys: String, CodingKey {
        case url
    }

    nonisolated init(from decoder: any Decoder) throws {
        let c = try? decoder.container(keyedBy: CodingKeys.self)
        self.url = try? c?.decodeIfPresent(URL.self, forKey: .url)
    }

    nonisolated func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(url, forKey: .url)
    }

    func body(content: OpenSwiftUI._ViewModifier_Content<Self>) -> some OpenSwiftUI.View {
        content
    }
}

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private struct CompatPassthroughModifier: OpenSwiftUI._ArchivableViewModifier {
    nonisolated init(from decoder: any Decoder) throws {}
    nonisolated func encode(to encoder: any Encoder) throws {}

    func body(content: OpenSwiftUI._ViewModifier_Content<Self>) -> some OpenSwiftUI.View {
        content
    }
}

@available(iOS 18.0, macOS 15.0, visionOS 2.0, *)
private struct CompatAccessoryBackgroundView: OpenSwiftUI._ArchivableView {
    nonisolated init(from decoder: any Decoder) throws {}
    nonisolated func encode(to encoder: any Encoder) throws {}

    var body: some OpenSwiftUI.View {
        OpenSwiftUI.Color.gray.opacity(0.20)
    }
}
#endif
