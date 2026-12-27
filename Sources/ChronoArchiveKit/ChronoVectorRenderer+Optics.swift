import CoreGraphics
import CoreImage
import Foundation

// MARK: - Optical Effect Previews

extension ChronoVectorRenderer {
    /// Draws a group through the same filter order `ChronoArchiveCompiler` encodes:
    /// blur, variable blur, alpha threshold, clip, then 3D rotation.
    static func drawOpticalGroup(
        _ g: ChronoNode.EffectGroupNode,
        isDark: Bool,
        previewTime: TimeInterval,
        cg: CGContext,
        registerHotspot: HotspotRegistration? = nil
    ) {
        let scale = renderScale
        let size = CGSize(width: max(1, g.width), height: max(1, g.height))
        let blurRadius = CGFloat(max(g.blurRadius ?? 0, g.variableBlur?.radius ?? 0))
        let overflow = g.clipCornerRadius == nil ? max(size.width, size.height) * 0.5 : 0
        let padding = (blurRadius * 3 + overflow).rounded(.up)
        let paddedRect = CGRect(origin: .zero, size: size).insetBy(dx: -padding, dy: -padding)

        func image(_ draw: (CGContext) -> Void) -> CIImage? {
            let rendered = try? makeRetinaCGImage(size: paddedRect.size, scale: scale) { layer in
                layer.translateBy(x: padding, y: padding)
                draw(layer)
            }
            return rendered.map { CIImage(cgImage: $0.image) }
        }

        guard var current = image({ layer in
            // Children draw into an offscreen layer, so map their bounds back to this group's space.
            let layerToGroup = layer.ctm.inverted()
            let registerInGroup: HotspotRegistration? = registerHotspot.map { register in
                { button, bounds in
                    register(button, bounds.applying(layer.ctm.concatenating(layerToGroup)))
                }
            }
            for child in g.children {
                drawNode(child, isDark: isDark, previewTime: previewTime, cg: layer, registerHotspot: registerInGroup)
            }
        }) else { return }
        let extent = current.extent
        let groupExtent = extent.insetBy(dx: padding * scale, dy: padding * scale)

        if let blur = g.blurRadius, blur > 0.05 {
            if g.blurIsOpaque == true {
                current = ChronoPreviewFilters.blur(
                    current.cropped(to: groupExtent).clampedToExtent(),
                    radius: CGFloat(blur) * scale
                )
                .cropped(to: groupExtent)
                .composited(over: CIImage(color: .clear).cropped(to: extent))
            } else {
                current = ChronoPreviewFilters.blur(current, radius: CGFloat(blur) * scale).cropped(to: extent)
            }
        }
        if let variable = g.variableBlur, variable.radius > 0.05,
           let mask = image({ drawVariableBlurMask(size: size, direction: variable.direction, cg: $0) }) {
            if variable.isOpaque {
                current = ChronoPreviewFilters.variableBlur(
                    current.cropped(to: groupExtent).clampedToExtent(),
                    mask: mask,
                    radius: CGFloat(variable.radius) * scale
                )
                .cropped(to: groupExtent)
                .composited(over: CIImage(color: .clear).cropped(to: extent))
            } else {
                let extendedMask = mask.cropped(to: groupExtent).clampedToExtent().cropped(to: extent)
                current = ChronoPreviewFilters.variableBlur(
                    current,
                    mask: extendedMask,
                    radius: CGFloat(variable.radius) * scale
                )
                .cropped(to: extent)
            }
        }
        if let threshold = g.alphaThreshold {
            current = ChronoPreviewFilters.alphaThreshold(
                current,
                threshold: CGFloat(threshold.threshold),
                color: threshold.color.rgba(isDark: isDark)
            )
        }
        if g.clipCornerRadius != nil,
           let flat = ChronoPreviewFilters.render(current, in: extent),
           let clipped = image({ layer in
               clipToGroup(g, cg: layer)
               drawUpright(flat, in: paddedRect, cg: layer)
           }) {
            current = clipped
        }
        if let rotation = g.rotation3D {
            let distance = max(size.width, size.height) / max(0.1, CGFloat(rotation.perspective))
            current = ChronoPreviewFilters.rotate3D(
                current,
                spec: rotation,
                anchor: CGPoint(x: extent.midX, y: extent.midY),
                perspectiveDistance: distance * scale
            )
        }

        let output = current.extent.integral
        guard let result = ChronoPreviewFilters.render(current, in: output) else { return }
        drawUpright(
            result,
            in: CGRect(
                x: paddedRect.minX + output.minX / scale,
                y: paddedRect.minY + (extent.maxY - output.maxY) / scale,
                width: output.width / scale,
                height: output.height / scale
            ),
            cg: cg
        )
    }

    /// Blurs everything already drawn behind `glass`, like the live `CABackdropLayer`.
    static func drawBackdrop(
        _ glass: ChronoNode.BackdropGlassNode,
        in rect: CGRect,
        path: CGPath,
        cg: CGContext
    ) {
        guard let snapshot = cg.makeImage() else { return }
        let deviceRect = cg.convertToDeviceSpace(rect)
        let scale = deviceRect.width / max(1, rect.width)
        let snapshotImage = CIImage(cgImage: snapshot)
        let source = glass.blurIsOpaque
            ? snapshotImage.clampedToExtent()
            : snapshotImage.cropped(to: deviceRect)
        let blurred = ChronoPreviewFilters.saturate(
            ChronoPreviewFilters.blur(source, radius: CGFloat(glass.blurRadius) * scale),
            amount: CGFloat(glass.saturation)
        )
        guard let image = ChronoPreviewFilters.render(blurred, in: deviceRect) else { return }
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        drawUpright(image, in: rect, cg: cg)
        cg.restoreGState()
    }

    static func clipToGroup(_ g: ChronoNode.EffectGroupNode, cg: CGContext) {
        guard let cornerRadius = g.clipCornerRadius, cornerRadius > 0.1 else { return }
        let rect = CGRect(x: 0, y: 0, width: g.width, height: g.height)
        let radius = min(CGFloat(cornerRadius), min(rect.width, rect.height) * 0.5)
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.clip()
    }

    private static func drawUpright(_ image: CGImage, in rect: CGRect, cg: CGContext) {
        cg.saveGState()
        cg.translateBy(x: rect.minX, y: rect.maxY)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(origin: .zero, size: rect.size))
        cg.restoreGState()
    }
}

extension ChronoNode.EffectGroupNode {
    var hasOpticalEffects: Bool {
        blurRadius != nil || variableBlur != nil || alphaThreshold != nil || rotation3D != nil
    }
}
