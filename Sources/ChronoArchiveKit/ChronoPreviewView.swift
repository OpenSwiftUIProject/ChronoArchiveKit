#if canImport(SwiftUI)
import SwiftUI

// MARK: - ChronoPreviewView

/// Cross-platform SwiftUI live widget & Live Activity preview supporting automatic animation playback and interactive hotspot testing.
public struct ChronoPreviewView: View {
    public var document: ChronoDocument
    public var family: ChronoWidgetFamily
    public var liveActivitySurface: ChronoLiveActivitySurface?
    public var cornerRadius: CGFloat
    public var colorSchemeOverride: ColorScheme?
    public var minimumAnimationInterval: TimeInterval
    public var onTapHotspot: ((URL) -> Void)?

    @Environment(\.colorScheme) private var environmentColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressedHotspotIndex: Int?

    public init(
        document: ChronoDocument,
        family: ChronoWidgetFamily = .systemMedium,
        cornerRadius: CGFloat = 22,
        colorSchemeOverride: ColorScheme? = nil,
        minimumAnimationInterval: TimeInterval = 1.0 / 24.0,
        onTapHotspot: ((URL) -> Void)? = nil
    ) {
        self.document = document
        self.family = family
        self.liveActivitySurface = nil
        self.cornerRadius = cornerRadius
        self.colorSchemeOverride = colorSchemeOverride
        self.minimumAnimationInterval = minimumAnimationInterval
        self.onTapHotspot = onTapHotspot
    }

    /// Previews a specific Live Activity surface (`.lockScreenBanner`, `.dynamicIslandExpanded`, `.dynamicIslandCompactLeading`, etc.).
    public init(
        document: ChronoDocument,
        liveActivitySurface: ChronoLiveActivitySurface,
        cornerRadius: CGFloat? = nil,
        colorSchemeOverride: ColorScheme? = nil,
        minimumAnimationInterval: TimeInterval = 1.0 / 24.0,
        onTapHotspot: ((URL) -> Void)? = nil
    ) {
        self.document = document
        self.family = .systemMedium
        self.liveActivitySurface = liveActivitySurface
        self.cornerRadius = cornerRadius ?? CGFloat(liveActivitySurface.defaultCornerRadius)
        self.colorSchemeOverride = colorSchemeOverride
        self.minimumAnimationInterval = minimumAnimationInterval
        self.onTapHotspot = onTapHotspot
    }

    private var effectiveDark: Bool {
        if liveActivitySurface?.isDynamicIsland == true {
            return true
        }
        return (colorSchemeOverride ?? environmentColorScheme) == .dark
    }

    public var body: some View {
        let targetPt = liveActivitySurface.map { document.preferredPointSize(for: $0) } ?? family.defaultPointSize
        let isAnimated = ChronoVectorRenderer.hasAnimatedEffects(document)
        let isIsland = liveActivitySurface?.isDynamicIsland == true

        Group {
            if isAnimated {
                TimelineView(.animation(minimumInterval: minimumAnimationInterval)) { context in
                    canvasBody(
                        targetPt: targetPt,
                        previewTime: context.date.timeIntervalSinceReferenceDate
                    )
                }
            } else {
                canvasBody(targetPt: targetPt, previewTime: 0)
            }
        }
        .aspectRatio(targetPt.width / max(1, targetPt.height), contentMode: .fit)
        .background(isIsland ? Color.black : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            if liveActivitySurface == .dynamicIslandExpanded {
                GeometryReader { geo in
                    let sx = geo.size.width / max(1, targetPt.width)
                    let sy = geo.size.height / max(1, targetPt.height)
                    Capsule()
                        .fill(Color(white: 0.08))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5))
                        .frame(width: 118 * sx, height: 32 * sy)
                        .position(x: geo.size.width * 0.5, y: 27 * sy)
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(isIsland ? Color.white.opacity(0.18) : Color.primary.opacity(0.10), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func canvasBody(targetPt: CGSize, previewTime: TimeInterval) -> some View {
        let rendered: (image: CGImage?, hotspots: [ChronoVectorRenderer.HotspotOverlay]) = {
            if let surface = liveActivitySurface {
                let res = ChronoVectorRenderer.renderLiveActivityPreview(
                    document: document,
                    surface: surface,
                    targetSize: targetPt,
                    isDark: effectiveDark,
                    previewTime: previewTime,
                    pressedHotspotIndex: reduceMotion ? nil : pressedHotspotIndex
                )
                return (res.image, res.hotspots)
            }
            return ChronoVectorRenderer.renderCompositePreview(
                document: document,
                canvasSize: targetPt,
                isDark: effectiveDark,
                previewTime: previewTime,
                pressedHotspotIndex: reduceMotion ? nil : pressedHotspotIndex
            )
        }()

        GeometryReader { geo in
            let sx = geo.size.width / max(1, targetPt.width)
            let sy = geo.size.height / max(1, targetPt.height)

            ZStack(alignment: .topLeading) {
                if let cgImage = rendered.image {
                    Image(decorative: cgImage, scale: ChronoVectorRenderer.renderScale)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    Color.secondary.opacity(0.15)
                }

                if let onTapHotspot {
                    ForEach(Array(rendered.hotspots.enumerated()), id: \.offset) { index, hotspot in
                        Button {
                            onTapHotspot(hotspot.url)
                        } label: {
                            Color.white.opacity(0.001)
                        }
                        .buttonStyle(HotspotButtonStyle(index: index, pressedIndex: $pressedHotspotIndex))
                        .frame(
                            width: max(1, hotspot.frame.width * sx),
                            height: max(1, hotspot.frame.height * sy)
                        )
                        .offset(
                            x: hotspot.frame.minX * sx,
                            y: hotspot.frame.minY * sy
                        )
                        .accessibilityLabel(hotspot.label)
                    }
                }
            }
        }
    }

    private struct HotspotButtonStyle: ButtonStyle {
        let index: Int
        @Binding var pressedIndex: Int?

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .onChange(of: configuration.isPressed) { _, isPressed in
                    if isPressed {
                        pressedIndex = index
                    } else if pressedIndex == index {
                        pressedIndex = nil
                    }
                }
                .onDisappear {
                    if pressedIndex == index { pressedIndex = nil }
                }
        }
    }
}

// MARK: - ChronoDynamicIslandCompactPreviewView

/// Composite Dynamic Island preview combining `[Compact Leading] + [TrueDepth Cutout] + [Compact Trailing]`
/// alongside the detached `[Minimal]` indicator at 1:1 point scale.
public struct ChronoDynamicIslandCompactPreviewView: View {
    public var document: ChronoDocument
    public var showsMinimal: Bool
    public var minimumAnimationInterval: TimeInterval

    public init(
        document: ChronoDocument,
        showsMinimal: Bool = true,
        minimumAnimationInterval: TimeInterval = 1.0 / 24.0
    ) {
        self.document = document
        self.showsMinimal = showsMinimal
        self.minimumAnimationInterval = minimumAnimationInterval
    }

    public var body: some View {
        let leadingSize = document.preferredPointSize(for: .dynamicIslandCompactLeading)
        let trailingSize = document.preferredPointSize(for: .dynamicIslandCompactTrailing)
        let minimalSize = document.preferredPointSize(for: .dynamicIslandMinimal)

        HStack(spacing: 14) {
            HStack(spacing: 8) {
                ChronoPreviewView(
                    document: document,
                    liveActivitySurface: .dynamicIslandCompactLeading,
                    minimumAnimationInterval: minimumAnimationInterval
                )
                .frame(width: leadingSize.width, height: leadingSize.height)

                HStack(spacing: 7) {
                    Circle()
                        .fill(Color(white: 0.11))
                        .frame(width: 10, height: 10)
                    Circle()
                        .fill(Color(red: 0.08, green: 0.11, blue: 0.22))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
                        .frame(width: 12, height: 12)
                }
                .padding(.horizontal, 16)

                ChronoPreviewView(
                    document: document,
                    liveActivitySurface: .dynamicIslandCompactTrailing,
                    minimumAnimationInterval: minimumAnimationInterval
                )
                .frame(width: trailingSize.width, height: trailingSize.height)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.black, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))

            if showsMinimal {
                ChronoPreviewView(
                    document: document,
                    liveActivitySurface: .dynamicIslandMinimal,
                    minimumAnimationInterval: minimumAnimationInterval
                )
                .frame(width: minimalSize.width, height: minimalSize.height)
                .padding(3)
                .background(Color.black, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
            }
        }
    }
}
#endif
