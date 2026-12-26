import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - ChronoVectorRenderer

/// CoreGraphics + CoreText `@3x` Retina layer rasterizer supporting full-color Apple Emoji, CJK typography,
/// multi-line text wrapping, ring gauges, sparklines, adaptive scale budgets, and live animation preview evaluation.
public enum ChronoVectorRenderer {
    public static let renderScale: CGFloat = 3.0

    public struct RenderedLayer: Sendable {
        public var pngData: Data
        public var pixelSize: CGSize
        public var scale: CGFloat
        public var frame: CGRect
    }

    public struct RenderedInteractiveButton: Sendable {
        public var pngData: Data
        public var pixelSize: CGSize
        public var scale: CGFloat
        public var frame: CGRect
        public var url: URL
        public var label: String
    }

    public struct HotspotOverlay: Sendable, Equatable {
        public var frame: CGRect
        public var url: URL
        public var label: String

        public init(frame: CGRect, url: URL, label: String) {
            self.frame = frame
            self.url = url
            self.label = label
        }
    }

    /// Returns `true` if `document` contains any `effectGroup` with offset, scale, rotation, or opacity animations.
    public static func hasAnimatedEffects(_ document: ChronoDocument) -> Bool {
        func check(_ nodes: [ChronoNode]) -> Bool {
            for node in nodes {
                if case .effectGroup(let g) = node {
                    if g.offsetAnimation != nil || g.scaleAnimation != nil || g.rotationAnimation != nil || g.opacityAnimation != nil {
                        return true
                    }
                    if check(g.children) { return true }
                }
            }
            return false
        }
        let entryAnimated = document.entries.contains {
            check($0.nodes) || check($0.smallNodes ?? []) || check($0.largeNodes ?? [])
        }
        if entryAnimated { return true }
        if let la = document.liveActivity {
            let specs = [la.banner, la.expanded, la.compactLeading, la.compactTrailing, la.minimal, la.small].compactMap { $0 }
            if specs.contains(where: { check($0.nodes) }) { return true }
        }
        return false
    }

    /// Renders a composite `@3x` preview `CGImage` alongside tappable hotspot rectangles for live in-app previews.
    public static func renderCompositePreview(
        document: ChronoDocument,
        family: ChronoWidgetFamily = .systemMedium,
        isDark: Bool,
        previewTime: TimeInterval = 0
    ) -> (image: CGImage?, hotspots: [HotspotOverlay]) {
        renderCompositePreview(
            document: document,
            canvasSize: family.defaultPointSize,
            isDark: isDark,
            previewTime: previewTime
        )
    }

    public static func renderCompositePreview(
        document: ChronoDocument,
        canvasSize: CGSize,
        isDark: Bool,
        previewTime: TimeInterval = 0
    ) -> (image: CGImage?, hotspots: [HotspotOverlay]) {
        renderCompositePreview(
            document: document,
            canvasSize: canvasSize,
            isDark: isDark,
            previewTime: previewTime,
            pressedHotspotIndex: nil
        )
    }

    internal static func renderCompositePreview(
        document: ChronoDocument,
        canvasSize: CGSize,
        isDark: Bool,
        previewTime: TimeInterval,
        pressedHotspotIndex: Int?
    ) -> (image: CGImage?, hotspots: [HotspotOverlay]) {
        let entry = document.entries.first ?? ChronoTimelineEntry(nodes: [])
        let resolvedNodes = entry.resolvedNodes(
            for: canvasSize,
            defaultDesignSize: document.defaultDesignSize,
            variables: document.variables,
            widgetID: document.id
        )

        var hotspots: [HotspotOverlay] = []
        let image = try? makeRetinaCGImage(size: canvasSize, scale: renderScale) { cg in
            let fullRect = CGRect(origin: .zero, size: canvasSize)
            if let background = document.background, !background.colors.isEmpty {
                drawGradient(background, in: fullRect, cornerRadius: 0, isDark: isDark, cg: cg)
            } else {
                let fallback = isDark
                    ? CGColor(srgbRed: 0.08, green: 0.10, blue: 0.15, alpha: 1)
                    : CGColor(srgbRed: 0.99, green: 0.985, blue: 0.97, alpha: 1)
                cg.setFillColor(fallback)
                cg.fill(fullRect)
            }
            // Record each button before its press transform so its hit area stays fixed.
            let deviceToCanvas = cg.ctm.inverted()
            func registerHotspot(_ button: ChronoNode.LinkButtonNode, bounds: CGRect) -> Bool {
                guard let url = URL(string: button.url) else { return false }
                let frame = bounds.applying(cg.ctm.concatenating(deviceToCanvas))
                let index = hotspots.count
                hotspots.append(HotspotOverlay(frame: frame, url: url, label: button.label))
                return index == pressedHotspotIndex
            }
            for node in resolvedNodes {
                drawNode(node, isDark: isDark, previewTime: previewTime, cg: cg, registerHotspot: registerHotspot)
            }
        }.image

        return (image, hotspots)
    }

    /// Renders a `@3x` composite preview `CGImage` and hotspot rectangles for a Live Activity presentation surface.
    public static func renderLiveActivityPreview(
        document: ChronoDocument,
        surface: ChronoLiveActivitySurface,
        targetSize: CGSize? = nil,
        isDark: Bool,
        previewTime: TimeInterval = 0
    ) -> (image: CGImage?, hotspots: [HotspotOverlay], pointSize: CGSize) {
        renderLiveActivityPreview(
            document: document,
            surface: surface,
            targetSize: targetSize,
            isDark: isDark,
            previewTime: previewTime,
            pressedHotspotIndex: nil
        )
    }

    internal static func renderLiveActivityPreview(
        document: ChronoDocument,
        surface: ChronoLiveActivitySurface,
        targetSize: CGSize? = nil,
        isDark: Bool,
        previewTime: TimeInterval,
        pressedHotspotIndex: Int?
    ) -> (image: CGImage?, hotspots: [HotspotOverlay], pointSize: CGSize) {
        let resolved = document.resolvedLiveActivitySurface(surface, targetSize: targetSize)
        let effectiveDark = surface.isDynamicIsland ? true : isDark
        var hotspots: [HotspotOverlay] = []

        let image = try? makeRetinaCGImage(size: resolved.size, scale: renderScale) { cg in
            let fullRect = CGRect(origin: .zero, size: resolved.size)
            if let background = resolved.background, !background.colors.isEmpty {
                drawGradient(background, in: fullRect, cornerRadius: 0, isDark: effectiveDark, cg: cg)
            } else if surface.isDynamicIsland {
                cg.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
                cg.fill(fullRect)
            } else {
                let fallback = effectiveDark
                    ? CGColor(srgbRed: 0.08, green: 0.10, blue: 0.15, alpha: 1)
                    : CGColor(srgbRed: 0.99, green: 0.985, blue: 0.97, alpha: 1)
                cg.setFillColor(fallback)
                cg.fill(fullRect)
            }
            let deviceToCanvas = cg.ctm.inverted()
            func registerHotspot(_ button: ChronoNode.LinkButtonNode, bounds: CGRect) -> Bool {
                guard let url = URL(string: button.url) else { return false }
                let frame = bounds.applying(cg.ctm.concatenating(deviceToCanvas))
                let index = hotspots.count
                hotspots.append(HotspotOverlay(frame: frame, url: url, label: button.label))
                return index == pressedHotspotIndex
            }
            for node in resolved.nodes {
                drawNode(node, isDark: effectiveDark, previewTime: previewTime, cg: cg, registerHotspot: registerHotspot)
            }
        }.image

        return (image, hotspots, resolved.size)
    }

    // MARK: - Modular Layer Rasterizers for Z-Ordered DisplayList Compilation

    public static func renderStaticBatchLayer(
        nodes: [ChronoNode],
        canvasSize: CGSize,
        background: ChronoGradient? = nil,
        isDark: Bool,
        drawsBackground: Bool = false
    ) throws -> RenderedLayer {
        let maxDim = max(1.0, max(canvasSize.width, canvasSize.height))
        let adaptiveScale = min(renderScale, max(2.0, 780.0 / maxDim))
        let png = try recordRetinaPNG(size: canvasSize, scale: adaptiveScale) { cg in
            let fullRect = CGRect(origin: .zero, size: canvasSize)
            if drawsBackground {
                if let background, !background.colors.isEmpty {
                    drawGradient(background, in: fullRect, cornerRadius: 0, isDark: isDark, cg: cg)
                } else {
                    let fallback = isDark
                        ? CGColor(srgbRed: 0.08, green: 0.10, blue: 0.15, alpha: 1)
                        : CGColor(srgbRed: 0.99, green: 0.985, blue: 0.97, alpha: 1)
                    cg.setFillColor(fallback)
                    cg.fill(fullRect)
                }
            }
            for node in nodes {
                drawNode(node, isDark: isDark, previewTime: 0, cg: cg)
            }
        }
        return RenderedLayer(
            pngData: png.data,
            pixelSize: png.pixelSize,
            scale: adaptiveScale,
            frame: CGRect(origin: .zero, size: canvasSize)
        )
    }

    internal static func renderButtonVisualLayer(
        _ btn: ChronoNode.LinkButtonNode,
        isDark: Bool
    ) throws -> RenderedLayer {
        let localSize = CGSize(width: max(1, btn.width), height: max(1, btn.height))
        let btnPNG = try recordRetinaPNG(size: localSize, scale: renderScale) { cg in
            drawLinkButtonVisual(btn, localSize: localSize, isDark: isDark, cg: cg)
        }
        return RenderedLayer(
            pngData: btnPNG.data,
            pixelSize: btnPNG.pixelSize,
            scale: renderScale,
            frame: CGRect(x: btn.x, y: btn.y, width: localSize.width, height: localSize.height)
        )
    }

    public static func renderButtonLayer(
        _ btn: ChronoNode.LinkButtonNode,
        isDark: Bool
    ) throws -> RenderedInteractiveButton? {
        let visual = try renderButtonVisualLayer(btn, isDark: isDark)
        guard let destination = URL(string: btn.url) else { return nil }
        return RenderedInteractiveButton(
            pngData: visual.pngData,
            pixelSize: visual.pixelSize,
            scale: visual.scale,
            frame: visual.frame,
            url: destination,
            label: btn.label
        )
    }

    public static func renderRoundedRectMaskLayer(
        size: CGSize,
        cornerRadius: CGFloat
    ) throws -> RenderedLayer {
        let maskScale: CGFloat = 2.0
        let png = try recordRetinaPNG(size: size, scale: maskScale) { cg in
            let rect = CGRect(origin: .zero, size: size)
            let r = min(cornerRadius, min(size.width, size.height) * 0.5)
            cg.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            cg.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
            cg.fillPath()
        }
        return RenderedLayer(
            pngData: png.data,
            pixelSize: png.pixelSize,
            scale: maskScale,
            frame: CGRect(origin: .zero, size: size)
        )
    }

    public static func renderGlassBorderLayer(
        _ glass: ChronoNode.BackdropGlassNode,
        isDark: Bool
    ) throws -> RenderedLayer? {
        guard let borderColor = glass.borderColor else { return nil }
        let localSize = CGSize(width: max(1, glass.width), height: max(1, glass.height))
        let png = try recordRetinaPNG(size: localSize, scale: renderScale) { cg in
            let inset = CGRect(origin: .zero, size: localSize).insetBy(dx: 0.75, dy: 0.75)
            let r = max(0, min(CGFloat(glass.cornerRadius) - 0.75, min(inset.width, inset.height) * 0.5))
            cg.setStrokeColor(borderColor.cgColor(isDark: isDark))
            cg.setLineWidth(1.2)
            cg.addPath(CGPath(roundedRect: inset, cornerWidth: r, cornerHeight: r, transform: nil))
            cg.strokePath()
        }
        return RenderedLayer(
            pngData: png.data,
            pixelSize: png.pixelSize,
            scale: renderScale,
            frame: CGRect(origin: .zero, size: localSize)
        )
    }

    public static func renderVariableBlurMaskLayer(
        size: CGSize,
        direction: ChronoNode.VariableBlurDirection
    ) throws -> RenderedLayer {
        let maskScale: CGFloat = 2.0
        let png = try recordRetinaPNG(size: size, scale: maskScale) { cg in
            drawVariableBlurMask(size: size, direction: direction, cg: cg)
        }
        return RenderedLayer(
            pngData: png.data,
            pixelSize: png.pixelSize,
            scale: maskScale,
            frame: CGRect(origin: .zero, size: size)
        )
    }

    static func drawVariableBlurMask(
        size: CGSize,
        direction: ChronoNode.VariableBlurDirection,
        cg: CGContext
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let c0 = CGColor(colorSpace: space, components: [1, 1, 1, 0])!
        let c1 = CGColor(colorSpace: space, components: [1, 1, 1, 1])!
        guard let grad = CGGradient(colorsSpace: space, colors: [c0, c1] as CFArray, locations: [0.0, 1.0]) else { return }

        switch direction {
        case .topToBottom:
            cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [.drawsAfterEndLocation])
        case .bottomToTop:
            cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: size.height), end: .zero, options: [.drawsAfterEndLocation])
        case .leftToRight:
            cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: size.width, y: 0), options: [.drawsAfterEndLocation])
        case .radial:
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let maxR = hypot(size.width, size.height) * 0.5
            cg.drawRadialGradient(grad, startCenter: center, startRadius: maxR * 0.15, endCenter: center, endRadius: maxR, options: [.drawsAfterEndLocation])
        }
    }

    // MARK: - CoreGraphics Bitmap Context Helpers

    static func makeRetinaCGImage(
        size: CGSize,
        scale: CGFloat,
        draw: (CGContext) -> Void
    ) throws -> (image: CGImage, pixelSize: CGSize) {
        let pxW = max(1, Int((size.width * scale).rounded()))
        let pxH = max(1, Int((size.height * scale).rounded()))
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let cg = CGContext(
            data: nil,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ChronoArchiveError.rasterizationFailed("Unable to allocate CGContext (\(pxW)x\(pxH)).")
        }

        cg.interpolationQuality = .high
        cg.setAllowsAntialiasing(true)
        cg.setShouldAntialias(true)
        cg.translateBy(x: 0, y: CGFloat(pxH))
        cg.scaleBy(x: CGFloat(pxW) / max(1, size.width), y: -CGFloat(pxH) / max(1, size.height))

        cg.saveGState()
        draw(cg)
        cg.restoreGState()

        guard let image = cg.makeImage() else {
            throw ChronoArchiveError.rasterizationFailed("CGContext.makeImage() returned nil.")
        }
        return (image, CGSize(width: CGFloat(pxW), height: CGFloat(pxH)))
    }

    private static func recordRetinaPNG(
        size: CGSize,
        scale: CGFloat,
        draw: (CGContext) -> Void
    ) throws -> (data: Data, pixelSize: CGSize) {
        let rendered = try makeRetinaCGImage(size: size, scale: scale, draw: draw)
        let mutableData = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(mutableData, UTType.png.identifier as CFString, 1, nil) else {
            throw ChronoArchiveError.rasterizationFailed("CGImageDestinationCreateWithData failed.")
        }
        CGImageDestinationAddImage(dest, rendered.image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw ChronoArchiveError.rasterizationFailed("CGImageDestinationFinalize failed.")
        }
        return (mutableData as Data, rendered.pixelSize)
    }

    // MARK: - Primitive Node Drawing

    /// Records a button from its bounds in the current drawing space, and returns whether it is being pressed.
    typealias HotspotRegistration = (_ button: ChronoNode.LinkButtonNode, _ bounds: CGRect) -> Bool

    private static func animProgress(
        time: TimeInterval,
        duration: Double,
        delay: Double,
        easeInOut: Bool,
        autoreverses: Bool
    ) -> Double {
        guard time > delay, duration > 0.05 else { return 0.0 }
        let elapsed = time - delay
        let cycle = elapsed / duration
        let cycleIdx = Int(floor(cycle))
        var frac = cycle - floor(cycle)
        if autoreverses && (cycleIdx % 2 == 1) {
            frac = 1.0 - frac
        }
        if easeInOut {
            return frac * frac * (3.0 - 2.0 * frac)
        }
        return frac
    }

    static func drawNode(
        _ node: ChronoNode,
        isDark: Bool,
        previewTime: TimeInterval,
        cg: CGContext,
        registerHotspot: HotspotRegistration? = nil
    ) {
        switch node {
        case .roundedRect(let n):
            let rect = CGRect(x: n.x, y: n.y, width: n.width, height: n.height)
            let radius = min(CGFloat(n.cornerRadius), min(rect.width, rect.height) * 0.5)
            let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            if let grad = n.gradient, !grad.colors.isEmpty {
                drawGradient(grad, in: rect, cornerRadius: radius, isDark: isDark, cg: cg)
            } else if let fill = n.fill {
                cg.saveGState()
                cg.setFillColor(fill.cgColor(isDark: isDark))
                cg.addPath(path)
                cg.fillPath()
                cg.restoreGState()
            }
            if let stroke = n.stroke {
                cg.saveGState()
                cg.setStrokeColor(stroke.cgColor(isDark: isDark))
                cg.setLineWidth(CGFloat(n.lineWidth ?? 1.0))
                cg.addPath(path)
                cg.strokePath()
                cg.restoreGState()
            }

        case .circle(let n):
            let r = CGFloat(n.radius)
            let rect = CGRect(x: CGFloat(n.cx) - r, y: CGFloat(n.cy) - r, width: r * 2, height: r * 2)
            if let fill = n.fill {
                cg.saveGState()
                cg.setFillColor(fill.cgColor(isDark: isDark))
                cg.fillEllipse(in: rect)
                cg.restoreGState()
            }
            if let stroke = n.stroke {
                cg.saveGState()
                cg.setStrokeColor(stroke.cgColor(isDark: isDark))
                cg.setLineWidth(CGFloat(n.lineWidth ?? 1.0))
                cg.strokeEllipse(in: rect)
                cg.restoreGState()
            }

        case .text(let n):
            drawRichText(
                n.text,
                x: CGFloat(n.x),
                y: CGFloat(n.y),
                fontSize: CGFloat(n.fontSize),
                weight: n.weight ?? .regular,
                design: n.design ?? .default,
                align: n.align ?? .left,
                maxWidth: n.maxWidth.map { CGFloat($0) },
                maxLines: n.maxLines ?? 1,
                lineSpacing: CGFloat(n.lineSpacing ?? 2.5),
                color: n.color.cgColor(isDark: isDark),
                cg: cg
            )

        case .badge(let n):
            drawBadge(n, isDark: isDark, cg: cg)

        case .progressBar(let n):
            let rect = CGRect(x: n.x, y: n.y, width: n.width, height: n.height)
            let radius = rect.height * 0.5
            let trackPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            cg.saveGState()
            cg.setFillColor(n.trackColor.cgColor(isDark: isDark))
            cg.addPath(trackPath)
            cg.fillPath()

            let clamped = max(0.0, min(1.0, CGFloat(n.progress)))
            if clamped > 0.01 {
                let fillWidth = max(rect.height, rect.width * clamped)
                let fillRect = CGRect(x: rect.minX, y: rect.minY, width: min(rect.width, fillWidth), height: rect.height)
                let fillPath = CGPath(roundedRect: fillRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
                cg.setFillColor(n.fillColor.cgColor(isDark: isDark))
                cg.addPath(fillPath)
                cg.fillPath()
            }
            cg.restoreGState()

        case .ringGauge(let n):
            drawRingGauge(n, isDark: isDark, cg: cg)

        case .sparkline(let n):
            drawSparkline(n, isDark: isDark, cg: cg)

        case .airmailStripe(let n):
            drawAirmailStripe(n, isDark: isDark, cg: cg)

        case .linkButton(let btn):
            cg.saveGState()
            cg.translateBy(x: CGFloat(btn.x), y: CGFloat(btn.y))
            let bounds = CGRect(x: 0, y: 0, width: max(1, btn.width), height: max(1, btn.height))
            if registerHotspot?(btn, bounds) == true, let scale = btn.effectivePressScale {
                cg.translateBy(x: bounds.midX, y: bounds.midY)
                cg.scaleBy(x: scale, y: scale)
                cg.translateBy(x: -bounds.midX, y: -bounds.midY)
            }
            drawLinkButtonVisual(btn, localSize: bounds.size, isDark: isDark, cg: cg)
            cg.restoreGState()

        case .backdropGlass(let glass):
            let rect = CGRect(x: glass.x, y: glass.y, width: glass.width, height: glass.height)
            let r = min(CGFloat(glass.cornerRadius), min(rect.width, rect.height) * 0.5)
            let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
            drawBackdrop(glass, in: rect, path: path, cg: cg)
            cg.saveGState()
            cg.setFillColor(glass.tint.cgColor(isDark: isDark))
            cg.addPath(path)
            cg.fillPath()
            if let border = glass.borderColor {
                cg.setStrokeColor(border.cgColor(isDark: isDark))
                cg.setLineWidth(1.1)
                cg.addPath(path)
                cg.strokePath()
            }
            cg.restoreGState()

        case .effectGroup(let g):
            cg.saveGState()
            var dx = g.x
            var dy = g.y
            if let oa = g.offsetAnimation {
                let p = animProgress(time: previewTime, duration: oa.duration, delay: oa.delay, easeInOut: oa.easeInOut, autoreverses: oa.autoreverses)
                dx += oa.fromX + (oa.toX - oa.fromX) * p
                dy += oa.fromY + (oa.toY - oa.fromY) * p
            }
            cg.translateBy(x: CGFloat(dx), y: CGFloat(dy))

            if let oa = g.opacityAnimation {
                let p = animProgress(time: previewTime, duration: oa.duration, delay: oa.delay, easeInOut: oa.easeInOut, autoreverses: oa.autoreverses)
                let alpha = oa.fromOpacity + (oa.toOpacity - oa.fromOpacity) * p
                cg.setAlpha(CGFloat(max(0, min(1, alpha))))
            }

            if let sa = g.scaleAnimation {
                let p = animProgress(time: previewTime, duration: sa.duration, delay: sa.delay, easeInOut: sa.easeInOut, autoreverses: sa.autoreverses)
                let sx = CGFloat(sa.resolvedFromScaleX + (sa.resolvedToScaleX - sa.resolvedFromScaleX) * p)
                let sy = CGFloat(sa.resolvedFromScaleY + (sa.resolvedToScaleY - sa.resolvedFromScaleY) * p)
                let ax = CGFloat(g.width * sa.anchorX)
                let ay = CGFloat(g.height * sa.anchorY)
                cg.translateBy(x: ax, y: ay)
                cg.scaleBy(x: sx, y: sy)
                cg.translateBy(x: -ax, y: -ay)
            }

            if let ra = g.rotationAnimation {
                let p = animProgress(time: previewTime, duration: ra.duration, delay: ra.delay, easeInOut: ra.easeInOut, autoreverses: ra.autoreverses)
                let deg = ra.fromDegrees + (ra.toDegrees - ra.fromDegrees) * p
                let ax = CGFloat(g.width * ra.anchorX)
                let ay = CGFloat(g.height * ra.anchorY)
                cg.translateBy(x: ax, y: ay)
                cg.rotate(by: CGFloat(deg * .pi / 180.0))
                cg.translateBy(x: -ax, y: -ay)
            }

            if g.opacityAnimation != nil {
                cg.beginTransparencyLayer(auxiliaryInfo: nil)
            }
            if g.hasOpticalEffects {
                drawOpticalGroup(g, isDark: isDark, previewTime: previewTime, cg: cg, registerHotspot: registerHotspot)
            } else {
                clipToGroup(g, cg: cg)
                for child in g.children {
                    drawNode(child, isDark: isDark, previewTime: previewTime, cg: cg, registerHotspot: registerHotspot)
                }
            }
            if g.opacityAnimation != nil {
                cg.endTransparencyLayer()
            }
            cg.restoreGState()
        }
    }

    private static func drawAirmailStripe(_ n: ChronoNode.AirmailStripeNode, isDark: Bool, cg: CGContext) {
        let rect = CGRect(x: n.x, y: n.y, width: n.width, height: n.height)
        cg.saveGState()
        cg.clip(to: rect)
        let stripeW: CGFloat = 10
        let gap: CGFloat = 7
        let period = (stripeW + gap) * 2
        let c1 = n.primaryColor.cgColor(isDark: isDark)
        let c2 = n.secondaryColor.cgColor(isDark: isDark)

        var cursor = rect.minX - rect.height * 2
        var idx = 0
        while cursor < rect.maxX + rect.height * 2 {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: cursor, y: rect.maxY))
            p.addLine(to: CGPoint(x: cursor + stripeW, y: rect.maxY))
            p.addLine(to: CGPoint(x: cursor + stripeW + rect.height, y: rect.minY))
            p.addLine(to: CGPoint(x: cursor + rect.height, y: rect.minY))
            p.closeSubpath()
            cg.setFillColor(idx.isMultiple(of: 2) ? c1 : c2)
            cg.addPath(p)
            cg.fillPath()
            cursor += period * 0.5
            idx += 1
        }
        cg.restoreGState()
    }

    private static func drawLinkButtonVisual(
        _ btn: ChronoNode.LinkButtonNode,
        localSize: CGSize,
        isDark: Bool,
        cg: CGContext
    ) {
        let rect = CGRect(origin: .zero, size: localSize)
        let radius = min(CGFloat(btn.cornerRadius), min(rect.width, rect.height) * 0.5)
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        cg.saveGState()
        cg.setFillColor(btn.background.cgColor(isDark: isDark))
        cg.addPath(path)
        cg.fillPath()

        if let border = btn.borderColor {
            let insetRect = rect.insetBy(dx: 0.5, dy: 0.5)
            let borderPath = CGPath(
                roundedRect: insetRect,
                cornerWidth: max(0, radius - 0.5),
                cornerHeight: max(0, radius - 0.5),
                transform: nil
            )
            cg.setStrokeColor(border.cgColor(isDark: isDark))
            cg.setLineWidth(1.0)
            cg.addPath(borderPath)
            cg.strokePath()
        }
        cg.restoreGState()

        let fg = btn.foreground.cgColor(isDark: isDark)
        let font = makeCTFont(size: CGFloat(btn.fontSize), weight: .semibold, design: .rounded)
        let maxTextW = max(10, localSize.width - (btn.icon != nil ? CGFloat(btn.fontSize) * 1.4 + 12 : 12))
        let line = makeSingleCTLine(btn.label, font: font, color: fg, maxWidth: maxTextW)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
        let textHeight = ascent + descent

        let iconSize: CGFloat = btn.icon != nil ? CGFloat(btn.fontSize) * 1.04 : 0
        let spacing: CGFloat = btn.icon != nil ? 4.5 : 0
        let totalWidth = iconSize + spacing + textWidth
        var startX = max(5, (localSize.width - totalWidth) * 0.5)

        if let icon = btn.icon {
            let iconRect = CGRect(
                x: startX,
                y: (localSize.height - iconSize) * 0.5,
                width: iconSize,
                height: iconSize
            )
            drawVectorIcon(icon, in: iconRect, color: fg, cg: cg)
            startX += iconSize + spacing
        }

        let baselineY = (localSize.height - textHeight) * 0.5 + ascent
        drawCTLineDirect(line, originX: startX, baselineY: baselineY, cg: cg)
    }

    private static func drawBadge(_ n: ChronoNode.BadgeNode, isDark: Bool, cg: CGContext) {
        let fg = n.foreground.cgColor(isDark: isDark)
        let font = makeCTFont(size: CGFloat(n.fontSize), weight: .semibold, design: .rounded)
        let line = makeSingleCTLine(n.text, font: font, color: fg, maxWidth: 240)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
        let textHeight = ascent + descent

        let h = CGFloat(n.height)
        let padX: CGFloat = max(7.5, h * 0.42)
        let iconSize: CGFloat = n.icon != nil ? CGFloat(n.fontSize) * 1.02 : 0
        let iconGap: CGFloat = n.icon != nil ? 4.0 : 0
        let totalW = padX * 2 + iconSize + iconGap + textWidth
        let rect = CGRect(x: CGFloat(n.x), y: CGFloat(n.y), width: totalW, height: h)
        let radius = h * 0.5
        let pill = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        cg.saveGState()
        cg.setFillColor(n.background.cgColor(isDark: isDark))
        cg.addPath(pill)
        cg.fillPath()
        cg.restoreGState()

        var cursorX = rect.minX + padX
        if let icon = n.icon {
            let iconRect = CGRect(
                x: cursorX,
                y: rect.minY + (h - iconSize) * 0.5,
                width: iconSize,
                height: iconSize
            )
            drawVectorIcon(icon, in: iconRect, color: fg, cg: cg)
            cursorX += iconSize + iconGap
        }

        let baselineY = rect.minY + (h - textHeight) * 0.5 + ascent
        drawCTLineDirect(line, originX: cursorX, baselineY: baselineY, cg: cg)
    }

    private static func drawRingGauge(_ n: ChronoNode.RingGaugeNode, isDark: Bool, cg: CGContext) {
        let center = CGPoint(x: n.cx, y: n.cy)
        let radius = CGFloat(n.radius)
        let lw = CGFloat(n.lineWidth)

        cg.saveGState()
        cg.setLineCap(.round)
        cg.setLineWidth(lw)
        cg.setStrokeColor(n.trackColor.cgColor(isDark: isDark))
        cg.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        cg.strokePath()

        let progress = max(0, min(1.0, CGFloat(n.progress)))
        if progress > 0.005 {
            let start = -CGFloat.pi * 0.5
            let end = start + (.pi * 2 * progress)
            cg.setStrokeColor(n.strokeColor.cgColor(isDark: isDark))
            cg.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
            cg.strokePath()
        }
        cg.restoreGState()

        let textColor = (n.textColor ?? n.strokeColor).cgColor(isDark: isDark)
        if let val = n.valueText {
            let valSize = max(9.5, radius * 0.42)
            let yOffset = n.labelText != nil ? center.y - valSize * 1.08 : center.y - valSize * 0.58
            drawRichText(
                val,
                x: center.x,
                y: yOffset,
                fontSize: valSize,
                weight: .bold,
                design: .rounded,
                align: .center,
                maxWidth: radius * 1.72,
                maxLines: 1,
                lineSpacing: 0,
                color: textColor,
                cg: cg
            )
        }
        if let lbl = n.labelText {
            let lblSize = max(7.5, radius * 0.26)
            drawRichText(
                lbl,
                x: center.x,
                y: center.y + lblSize * 0.42,
                fontSize: lblSize,
                weight: .medium,
                design: .rounded,
                align: .center,
                maxWidth: radius * 1.72,
                maxLines: 1,
                lineSpacing: 0,
                color: textColor.copy(alpha: 0.76) ?? textColor,
                cg: cg
            )
        }
    }

    private static func drawSparkline(_ n: ChronoNode.SparklineNode, isDark: Bool, cg: CGContext) {
        guard !n.values.isEmpty else { return }
        let rect = CGRect(x: n.x, y: n.y, width: n.width, height: n.height)
        let maxVal = max(n.values.max() ?? 1, 0.001)
        let minVal = min(n.values.min() ?? 0, maxVal)
        let span = max(maxVal - minVal, maxVal * 0.25, 0.001)
        let color = n.color.cgColor(isDark: isDark)

        cg.saveGState()
        switch n.style ?? .bars {
        case .bars:
            let count = CGFloat(n.values.count)
            let gap = max(2.0, rect.width * 0.04)
            let barW = max(2.0, (rect.width - gap * (count - 1)) / count)
            for (idx, val) in n.values.enumerated() {
                let norm = max(0.15, min(1.0, (val - minVal * 0.65) / max(maxVal - minVal * 0.65, 0.001)))
                let barH = rect.height * CGFloat(norm)
                let bx = rect.minX + CGFloat(idx) * (barW + gap)
                let by = rect.maxY - barH
                let barRect = CGRect(x: bx, y: by, width: barW, height: barH)
                let r = min(barW * 0.45, 4.0)
                let alpha: CGFloat = idx == n.values.count - 1 ? 1.0 : (0.42 + 0.45 * CGFloat(idx) / max(1, count - 1))
                cg.setFillColor(color.copy(alpha: alpha * color.alpha) ?? color)
                cg.addPath(CGPath(roundedRect: barRect, cornerWidth: r, cornerHeight: r, transform: nil))
                cg.fillPath()
            }

        case .line:
            guard n.values.count >= 2 else {
                cg.restoreGState()
                return
            }
            let path = CGMutablePath()
            for (idx, val) in n.values.enumerated() {
                let px = rect.minX + rect.width * CGFloat(idx) / CGFloat(n.values.count - 1)
                let norm = CGFloat((val - minVal) / span)
                let py = rect.maxY - rect.height * (0.12 + 0.78 * norm)
                if idx == 0 {
                    path.move(to: CGPoint(x: px, y: py))
                } else {
                    path.addLine(to: CGPoint(x: px, y: py))
                }
            }
            cg.setStrokeColor(color)
            cg.setLineWidth(2.2)
            cg.setLineJoin(.round)
            cg.setLineCap(.round)
            cg.addPath(path)
            cg.strokePath()
        }
        cg.restoreGState()
    }

    private static func drawGradient(
        _ spec: ChronoGradient,
        in rect: CGRect,
        cornerRadius: CGFloat,
        isDark: Bool,
        cg: CGContext
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let cgColors = spec.colors.map { $0.cgColor(isDark: isDark) } as CFArray
        guard let grad = CGGradient(colorsSpace: space, colors: cgColors, locations: nil) else { return }

        cg.saveGState()
        if cornerRadius > 0 {
            let clip = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
            cg.addPath(clip)
            cg.clip()
        } else {
            cg.clip(to: rect)
        }
        let start = CGPoint(
            x: rect.minX + rect.width * CGFloat(spec.startX),
            y: rect.minY + rect.height * CGFloat(spec.startY)
        )
        let end = CGPoint(
            x: rect.minX + rect.width * CGFloat(spec.endX),
            y: rect.minY + rect.height * CGFloat(spec.endY)
        )
        cg.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        cg.restoreGState()
    }

    // MARK: - CoreText Direct Drawing

    private static func makeCTFont(
        size: CGFloat,
        weight: ChronoFontWeight,
        design: ChronoFontDesign
    ) -> CTFont {
        let ctWeight: CGFloat = switch weight {
        case .light: -0.4
        case .regular: 0.0
        case .medium: 0.23
        case .semibold: 0.3
        case .bold: 0.4
        case .heavy: 0.56
        }

        let base = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("HelveticaNeue" as CFString, size, nil)
        var traits: [String: Any] = [
            kCTFontWeightTrait as String: ctWeight,
        ]
        switch design {
        case .monospaced:
            traits["NSCTFontUIFontDesignTrait"] = "NSCTFontUIFontDesignMonospaced"
        case .rounded:
            traits["NSCTFontUIFontDesignTrait"] = "NSCTFontUIFontDesignRounded"
        case .serif:
            traits["NSCTFontUIFontDesignTrait"] = "NSCTFontUIFontDesignSerif"
        case .default:
            break
        }
        let attrs: [String: Any] = [
            kCTFontTraitsAttribute as String: traits,
        ]
        let desc = CTFontDescriptorCreateCopyWithAttributes(CTFontCopyFontDescriptor(base), attrs as CFDictionary)
        return CTFontCreateCopyWithAttributes(base, size, nil, desc)
    }

    private static func makeSingleCTLine(
        _ text: String,
        font: CTFont,
        color: CGColor,
        maxWidth: CGFloat?
    ) -> CTLine {
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color,
        ]
        let attrStr = CFAttributedStringCreate(nil, text as CFString, attrs as CFDictionary)!
        let fullLine = CTLineCreateWithAttributedString(attrStr)
        guard let maxWidth, maxWidth > 4 else { return fullLine }
        let width = CGFloat(CTLineGetTypographicBounds(fullLine, nil, nil, nil))
        guard width > maxWidth else { return fullLine }
        let ellipsisAttr = CFAttributedStringCreate(nil, "…" as CFString, attrs as CFDictionary)!
        let ellipsisToken = CTLineCreateWithAttributedString(ellipsisAttr)
        return CTLineCreateTruncatedLine(fullLine, Double(maxWidth), .end, ellipsisToken) ?? fullLine
    }

    private static func drawCTLineDirect(
        _ line: CTLine,
        originX: CGFloat,
        baselineY: CGFloat,
        cg: CGContext
    ) {
        cg.saveGState()
        cg.translateBy(x: originX, y: baselineY)
        cg.scaleBy(x: 1.0, y: -1.0)
        cg.textMatrix = .identity
        cg.textPosition = .zero
        CTLineDraw(line, cg)
        cg.restoreGState()
    }

    private static func drawRichText(
        _ text: String,
        x: CGFloat,
        y: CGFloat,
        fontSize: CGFloat,
        weight: ChronoFontWeight,
        design: ChronoFontDesign,
        align: ChronoTextAlign,
        maxWidth: CGFloat?,
        maxLines: Int,
        lineSpacing: CGFloat,
        color: CGColor,
        cg: CGContext
    ) {
        guard !text.isEmpty else { return }
        let font = makeCTFont(size: fontSize, weight: weight, design: design)

        if maxLines <= 1 && !text.contains("\n") {
            let line = makeSingleCTLine(text, font: font, color: color, maxWidth: maxWidth)
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
            let alignedX: CGFloat = switch align {
            case .left: x
            case .center: x - width * 0.5
            case .right: x - width
            }
            drawCTLineDirect(line, originX: alignedX, baselineY: y + ascent, cg: cg)
            return
        }

        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color,
        ]
        let wrapWidth = Double(max(24, maxWidth ?? 280))
        let explicitParagraphs = text.components(separatedBy: "\n")
        var renderedLines = 0
        var cursorY = y

        for paragraph in explicitParagraphs {
            if renderedLines >= maxLines { break }
            if paragraph.isEmpty {
                cursorY += fontSize + lineSpacing
                renderedLines += 1
                continue
            }
            let nsString = paragraph as NSString
            let attrStr = CFAttributedStringCreate(nil, nsString, attrs as CFDictionary)!
            let typesetter = CTTypesetterCreateWithAttributedString(attrStr)
            var startIndex: CFIndex = 0
            let totalLen = nsString.length

            while startIndex < totalLen && renderedLines < maxLines {
                let isLastAllowed = (renderedLines == maxLines - 1)
                let count = CTTypesetterSuggestLineBreak(typesetter, startIndex, wrapWidth)
                let lineRange = CFRange(location: startIndex, length: isLastAllowed ? (totalLen - startIndex) : max(1, count))
                var line = CTTypesetterCreateLine(typesetter, lineRange)
                if isLastAllowed && (startIndex + count < totalLen) {
                    let ellipsisAttr = CFAttributedStringCreate(nil, "…" as CFString, attrs as CFDictionary)!
                    let token = CTLineCreateWithAttributedString(ellipsisAttr)
                    line = CTLineCreateTruncatedLine(line, wrapWidth, .end, token) ?? line
                }

                var ascent: CGFloat = 0
                var descent: CGFloat = 0
                let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
                let alignedX: CGFloat = switch align {
                case .left: x
                case .center: x - width * 0.5
                case .right: x - width
                }
                drawCTLineDirect(line, originX: alignedX, baselineY: cursorY + ascent, cg: cg)
                cursorY += ascent + descent + lineSpacing
                renderedLines += 1
                startIndex += max(1, count)
            }
        }
    }

    // MARK: - Vector Icons

    private static func drawVectorIcon(
        _ icon: ChronoVectorIcon,
        in rect: CGRect,
        color: CGColor,
        cg: CGContext
    ) {
        cg.saveGState()
        cg.setFillColor(color)
        cg.setStrokeColor(color)
        cg.setLineCap(.round)
        cg.setLineJoin(.round)

        let x = rect.minX
        let y = rect.minY
        let w = rect.width
        let h = rect.height

        switch icon {
        case .sparkles:
            let p = CGMutablePath()
            let cx = x + w * 0.5, cy = y + h * 0.5
            p.move(to: CGPoint(x: cx, y: y + h * 0.06))
            p.addQuadCurve(to: CGPoint(x: x + w * 0.94, y: cy), control: CGPoint(x: cx, y: cy))
            p.addQuadCurve(to: CGPoint(x: cx, y: y + h * 0.94), control: CGPoint(x: cx, y: cy))
            p.addQuadCurve(to: CGPoint(x: x + w * 0.06, y: cy), control: CGPoint(x: cx, y: cy))
            p.addQuadCurve(to: CGPoint(x: cx, y: y + h * 0.06), control: CGPoint(x: cx, y: cy))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .bolt:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.58, y: y + h * 0.06))
            p.addLine(to: CGPoint(x: x + w * 0.18, y: y + h * 0.54))
            p.addLine(to: CGPoint(x: x + w * 0.48, y: y + h * 0.54))
            p.addLine(to: CGPoint(x: x + w * 0.40, y: y + h * 0.94))
            p.addLine(to: CGPoint(x: x + w * 0.82, y: y + h * 0.44))
            p.addLine(to: CGPoint(x: x + w * 0.52, y: y + h * 0.44))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .check:
            cg.setLineWidth(max(1.4, w * 0.15))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.16, y: y + h * 0.54))
            p.addLine(to: CGPoint(x: x + w * 0.42, y: y + h * 0.78))
            p.addLine(to: CGPoint(x: x + w * 0.86, y: y + h * 0.24))
            cg.addPath(p)
            cg.strokePath()

        case .plus:
            cg.setLineWidth(max(1.4, w * 0.15))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.16))
            p.addLine(to: CGPoint(x: x + w * 0.50, y: y + h * 0.84))
            p.move(to: CGPoint(x: x + w * 0.16, y: y + h * 0.50))
            p.addLine(to: CGPoint(x: x + w * 0.84, y: y + h * 0.50))
            cg.addPath(p)
            cg.strokePath()

        case .heart:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.86))
            p.addCurve(to: CGPoint(x: x + w * 0.10, y: y + h * 0.36), control1: CGPoint(x: x + w * 0.22, y: y + h * 0.68), control2: CGPoint(x: x + w * 0.10, y: y + h * 0.52))
            p.addCurve(to: CGPoint(x: x + w * 0.50, y: y + h * 0.30), control1: CGPoint(x: x + w * 0.10, y: y + h * 0.14), control2: CGPoint(x: x + w * 0.38, y: y + h * 0.14))
            p.addCurve(to: CGPoint(x: x + w * 0.90, y: y + h * 0.36), control1: CGPoint(x: x + w * 0.62, y: y + h * 0.14), control2: CGPoint(x: x + w * 0.90, y: y + h * 0.14))
            p.addCurve(to: CGPoint(x: x + w * 0.50, y: y + h * 0.86), control1: CGPoint(x: x + w * 0.90, y: y + h * 0.52), control2: CGPoint(x: x + w * 0.78, y: y + h * 0.68))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .star:
            let p = CGMutablePath()
            let cx = x + w * 0.5, cy = y + h * 0.5
            let outerR = min(w, h) * 0.46
            let innerR = outerR * 0.42
            for i in 0..<10 {
                let angle = -CGFloat.pi * 0.5 + CGFloat(i) * (.pi / 5.0)
                let r = i.isMultiple(of: 2) ? outerR : innerR
                let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .flame:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.52, y: y + h * 0.08))
            p.addCurve(to: CGPoint(x: x + w * 0.82, y: y + h * 0.62), control1: CGPoint(x: x + w * 0.76, y: y + h * 0.28), control2: CGPoint(x: x + w * 0.86, y: y + h * 0.45))
            p.addCurve(to: CGPoint(x: x + w * 0.20, y: y + h * 0.62), control1: CGPoint(x: x + w * 0.78, y: y + h * 0.94), control2: CGPoint(x: x + w * 0.22, y: y + h * 0.94))
            p.addCurve(to: CGPoint(x: x + w * 0.52, y: y + h * 0.08), control1: CGPoint(x: x + w * 0.18, y: y + h * 0.38), control2: CGPoint(x: x + w * 0.38, y: y + h * 0.24))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .clock:
            cg.setLineWidth(max(1.2, w * 0.12))
            cg.strokeEllipse(in: rect.insetBy(dx: w * 0.10, dy: h * 0.10))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.26))
            p.addLine(to: CGPoint(x: x + w * 0.50, y: y + h * 0.52))
            p.addLine(to: CGPoint(x: x + w * 0.70, y: y + h * 0.62))
            cg.addPath(p)
            cg.strokePath()

        case .calendar:
            cg.setLineWidth(max(1.1, w * 0.11))
            let box = CGRect(x: x + w * 0.12, y: y + h * 0.20, width: w * 0.76, height: h * 0.68)
            cg.addPath(CGPath(roundedRect: box, cornerWidth: 2, cornerHeight: 2, transform: nil))
            cg.strokePath()
            cg.fill(CGRect(x: x + w * 0.12, y: y + h * 0.20, width: w * 0.76, height: h * 0.20))

        case .bell:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.50, y: y + h * 0.10))
            p.addCurve(to: CGPoint(x: x + w * 0.80, y: y + h * 0.62), control1: CGPoint(x: x + w * 0.72, y: y + h * 0.12), control2: CGPoint(x: x + w * 0.76, y: y + h * 0.42))
            p.addLine(to: CGPoint(x: x + w * 0.86, y: y + h * 0.74))
            p.addLine(to: CGPoint(x: x + w * 0.14, y: y + h * 0.74))
            p.addLine(to: CGPoint(x: x + w * 0.20, y: y + h * 0.62))
            p.addCurve(to: CGPoint(x: x + w * 0.50, y: y + h * 0.10), control1: CGPoint(x: x + w * 0.24, y: y + h * 0.42), control2: CGPoint(x: x + w * 0.28, y: y + h * 0.12))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()
            cg.fillEllipse(in: CGRect(x: x + w * 0.39, y: y + h * 0.78, width: w * 0.22, height: h * 0.16))

        case .mail:
            cg.setLineWidth(max(1.1, w * 0.11))
            let box = CGRect(x: x + w * 0.10, y: y + h * 0.22, width: w * 0.80, height: h * 0.56)
            cg.addPath(CGPath(roundedRect: box, cornerWidth: 2, cornerHeight: 2, transform: nil))
            cg.strokePath()
            let p = CGMutablePath()
            p.move(to: CGPoint(x: box.minX, y: box.minY + 1))
            p.addLine(to: CGPoint(x: box.midX, y: box.midY + h * 0.06))
            p.addLine(to: CGPoint(x: box.maxX, y: box.minY + 1))
            cg.addPath(p)
            cg.strokePath()

        case .trophy:
            let cup = CGRect(x: x + w * 0.26, y: y + h * 0.14, width: w * 0.48, height: h * 0.42)
            cg.addPath(CGPath(roundedRect: cup, cornerWidth: 3, cornerHeight: 3, transform: nil))
            cg.fillPath()
            cg.fill(CGRect(x: x + w * 0.44, y: y + h * 0.54, width: w * 0.12, height: h * 0.22))
            cg.fill(CGRect(x: x + w * 0.28, y: y + h * 0.76, width: w * 0.44, height: h * 0.12))

        case .moon:
            let p = CGMutablePath()
            p.addArc(center: CGPoint(x: x + w * 0.50, y: y + h * 0.50), radius: w * 0.38, startAngle: 0.4, endAngle: 4.5, clockwise: false)
            p.addArc(center: CGPoint(x: x + w * 0.64, y: y + h * 0.38), radius: w * 0.30, startAngle: 4.3, endAngle: 0.6, clockwise: true)
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .refresh:
            cg.setLineWidth(max(1.2, w * 0.13))
            cg.addArc(center: CGPoint(x: x + w * 0.50, y: y + h * 0.50), radius: w * 0.34, startAngle: 0.4, endAngle: 5.4, clockwise: false)
            cg.strokePath()

        case .play:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.24, y: y + h * 0.16))
            p.addLine(to: CGPoint(x: x + w * 0.84, y: y + h * 0.50))
            p.addLine(to: CGPoint(x: x + w * 0.24, y: y + h * 0.84))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .cart:
            cg.setLineWidth(max(1.2, w * 0.12))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.08, y: y + h * 0.18))
            p.addLine(to: CGPoint(x: x + w * 0.24, y: y + h * 0.18))
            p.addLine(to: CGPoint(x: x + w * 0.36, y: y + h * 0.66))
            p.addLine(to: CGPoint(x: x + w * 0.82, y: y + h * 0.66))
            p.addLine(to: CGPoint(x: x + w * 0.90, y: y + h * 0.32))
            p.addLine(to: CGPoint(x: x + w * 0.28, y: y + h * 0.32))
            cg.addPath(p)
            cg.strokePath()
            cg.fillEllipse(in: CGRect(x: x + w * 0.34, y: y + h * 0.76, width: w * 0.16, height: h * 0.16))
            cg.fillEllipse(in: CGRect(x: x + w * 0.68, y: y + h * 0.76, width: w * 0.16, height: h * 0.16))

        case .server:
            let r1 = CGRect(x: x + w * 0.12, y: y + h * 0.14, width: w * 0.76, height: h * 0.30)
            let r2 = CGRect(x: x + w * 0.12, y: y + h * 0.56, width: w * 0.76, height: h * 0.30)
            cg.setLineWidth(max(1.1, w * 0.11))
            cg.addPath(CGPath(roundedRect: r1, cornerWidth: 2, cornerHeight: 2, transform: nil))
            cg.addPath(CGPath(roundedRect: r2, cornerWidth: 2, cornerHeight: 2, transform: nil))
            cg.strokePath()

        case .plane:
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.92, y: y + h * 0.50))
            p.addLine(to: CGPoint(x: x + w * 0.58, y: y + h * 0.40))
            p.addLine(to: CGPoint(x: x + w * 0.32, y: y + h * 0.12))
            p.addLine(to: CGPoint(x: x + w * 0.24, y: y + h * 0.12))
            p.addLine(to: CGPoint(x: x + w * 0.38, y: y + h * 0.42))
            p.addLine(to: CGPoint(x: x + w * 0.12, y: y + h * 0.46))
            p.addLine(to: CGPoint(x: x + w * 0.12, y: y + h * 0.54))
            p.addLine(to: CGPoint(x: x + w * 0.38, y: y + h * 0.58))
            p.addLine(to: CGPoint(x: x + w * 0.24, y: y + h * 0.88))
            p.addLine(to: CGPoint(x: x + w * 0.32, y: y + h * 0.88))
            p.addLine(to: CGPoint(x: x + w * 0.58, y: y + h * 0.60))
            p.closeSubpath()
            cg.addPath(p)
            cg.fillPath()

        case .qrcode:
            let u = w * 0.36
            cg.setLineWidth(max(1.1, w * 0.10))
            cg.stroke(CGRect(x: x + w * 0.10, y: y + h * 0.10, width: u, height: u))
            cg.stroke(CGRect(x: x + w * 0.54, y: y + h * 0.10, width: u, height: u))
            cg.stroke(CGRect(x: x + w * 0.10, y: y + h * 0.54, width: u, height: u))
            cg.fill(CGRect(x: x + w * 0.56, y: y + h * 0.56, width: w * 0.30, height: h * 0.30))

        case .map:
            cg.setLineWidth(max(1.1, w * 0.11))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x + w * 0.10, y: y + h * 0.22))
            p.addLine(to: CGPoint(x: x + w * 0.36, y: y + h * 0.12))
            p.addLine(to: CGPoint(x: x + w * 0.64, y: y + h * 0.24))
            p.addLine(to: CGPoint(x: x + w * 0.90, y: y + h * 0.14))
            p.addLine(to: CGPoint(x: x + w * 0.90, y: y + h * 0.78))
            p.addLine(to: CGPoint(x: x + w * 0.64, y: y + h * 0.88))
            p.addLine(to: CGPoint(x: x + w * 0.36, y: y + h * 0.76))
            p.addLine(to: CGPoint(x: x + w * 0.10, y: y + h * 0.86))
            p.closeSubpath()
            cg.addPath(p)
            cg.strokePath()
        }
        cg.restoreGState()
    }
}
