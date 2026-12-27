#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

// MARK: - ChronoRGBA

/// sRGB color representation with IEC 61966-2-1 linear conversion for archived `ResolvedColor` payloads.
public struct ChronoRGBA: Sendable, Equatable, Hashable, Codable {
    public var r: CGFloat
    public var g: CGFloat
    public var b: CGFloat
    public var a: CGFloat

    public init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    /// Parses `#RGB`, `#RRGGBB`, or `#RRGGBBAA` hex color strings.
    public init(hex: String, fallback: ChronoRGBA = ChronoRGBA(r: 0, g: 0, b: 0, a: 1)) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        var val: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&val) else {
            self = fallback
            return
        }
        switch cleaned.count {
        case 3:
            let r4 = CGFloat((val >> 8) & 0xF) / 15.0
            let g4 = CGFloat((val >> 4) & 0xF) / 15.0
            let b4 = CGFloat(val & 0xF) / 15.0
            self.init(r: r4, g: g4, b: b4, a: 1.0)
        case 6:
            self.init(
                r: CGFloat((val >> 16) & 0xFF) / 255.0,
                g: CGFloat((val >> 8) & 0xFF) / 255.0,
                b: CGFloat(val & 0xFF) / 255.0,
                a: 1.0
            )
        case 8:
            self.init(
                r: CGFloat((val >> 24) & 0xFF) / 255.0,
                g: CGFloat((val >> 16) & 0xFF) / 255.0,
                b: CGFloat((val >> 8) & 0xFF) / 255.0,
                a: CGFloat(val & 0xFF) / 255.0
            )
        default:
            self = fallback
        }
    }

    public static let white = ChronoRGBA(r: 1, g: 1, b: 1, a: 1)
    public static let black = ChronoRGBA(r: 0, g: 0, b: 0, a: 1)
    public static let clear = ChronoRGBA(r: 0, g: 0, b: 0, a: 0)
}

// MARK: - ChronoAnimationCurve & ChronoAnimationSpec

/// Cubic Bezier timing curve for archived `DisplayList.Effect.animation` (`CodableAnimation`).
public enum ChronoAnimationCurve: Sendable, Equatable, Codable {
    case linear
    case easeInOut
    case easeIn
    case easeOut
    case cubicBezier(c1x: Double, c1y: Double, c2x: Double, c2y: Double)

    public var controlPoints: (c1x: Double, c1y: Double, c2x: Double, c2y: Double)? {
        switch self {
        case .linear:
            return nil
        case .easeInOut:
            return (0.42, 0.0, 0.58, 1.0)
        case .easeIn:
            return (0.42, 0.0, 1.0, 1.0)
        case .easeOut:
            return (0.0, 0.0, 0.58, 1.0)
        case .cubicBezier(let c1x, let c1y, let c2x, let c2y):
            return (c1x, c1y, c2x, c2y)
        }
    }
}

/// Specification for a CoreAnimation-backed `CodableAnimation` embedded inside a `.chrono-timeline` archive.
public struct ChronoAnimationSpec: Sendable, Equatable, Codable {
    public var duration: Double
    public var curve: ChronoAnimationCurve
    public var delay: Double
    public var repeatForever: Bool
    public var repeatCount: Int?
    public var autoreverses: Bool

    public init(
        duration: Double = 2.0,
        curve: ChronoAnimationCurve = .easeInOut,
        delay: Double = 0,
        repeatForever: Bool = true,
        repeatCount: Int? = nil,
        autoreverses: Bool = true
    ) {
        self.duration = duration
        self.curve = curve
        self.delay = delay
        self.repeatForever = repeatForever
        self.repeatCount = repeatCount
        self.autoreverses = autoreverses
    }

    public static func infiniteLinear(duration: Double) -> ChronoAnimationSpec {
        ChronoAnimationSpec(
            duration: duration,
            curve: .linear,
            repeatForever: true,
            autoreverses: false
        )
    }

    public static func infiniteEaseInOut(duration: Double, autoreverses: Bool = true, delay: Double = 0) -> ChronoAnimationSpec {
        ChronoAnimationSpec(
            duration: duration,
            curve: .easeInOut,
            delay: delay,
            repeatForever: true,
            autoreverses: autoreverses
        )
    }
}

// MARK: - DisplayListArchiveBuilder

/// Low-level `DisplayList` Protobuf message builder for `.chrono-timeline` widget archives.
///
/// Supports standard drawing items, interactive `ArchivableLinkModifier` / `WidgetURLModifier` hotspots,
/// live `CABackdropLayer` materials, `CAFilter`-backed `GraphicsFilter` operators (`blur`, `variableBlur`,
/// `alphaThreshold`, `saturation`, `hueRotation`), 3D perspective transforms, and continuous 60/120fps
/// `DisplayList.Effect.animation` (`CodableEffectAnimation`) loops.
public enum DisplayListArchiveBuilder {
    /// Bitmask value (`1 << 3`) marking a `DisplayList` subtree as containing interactive controls.
    public static let archivesInteractiveControlsMask: UInt8 = 1 << 3

    /// SwiftUI `StrongHash(of: false)` (`SHA-1([0x00])`), matched by `content.temporalState(isPressed)` when unpressed.
    public static let boolFalseStateHash = Data([
        0x5B, 0xA9, 0x3C, 0x9D, 0xB0, 0xCF, 0xF9, 0x3F, 0x52, 0xB5,
        0x21, 0xD7, 0x42, 0x0E, 0x43, 0xF6, 0xED, 0xA2, 0x78, 0x4F,
    ])

    /// SwiftUI `StrongHash(of: true)` (`SHA-1([0x01])`), matched by `content.temporalState(isPressed)` when pressed.
    public static let boolTrueStateHash = Data([
        0xBF, 0x8B, 0x45, 0x30, 0xD8, 0xD2, 0x46, 0xDD, 0x74, 0xAC,
        0x53, 0xA1, 0x34, 0x71, 0xBB, 0xA1, 0x79, 0x41, 0xDF, 0xF7,
    ])

    // MARK: Geometry & Color Primitives

    public static func encodeSize(_ size: CGSize) -> Data {
        ChronoProtobufEncoder.encode { enc in
            enc.cgFloatField(1, size.width)
            enc.cgFloatField(2, size.height)
        }
    }

    public static func encodeUnitPoint(_ point: CGPoint) -> Data {
        ChronoProtobufEncoder.encode { enc in
            enc.cgFloatField(1, point.x)
            enc.cgFloatField(2, point.y)
        }
    }

    public static func encodeRect(_ rect: CGRect) -> Data {
        ChronoProtobufEncoder.encode { enc in
            enc.cgFloatField(1, rect.origin.x)
            enc.cgFloatField(2, rect.origin.y)
            enc.cgFloatField(3, rect.size.width)
            enc.cgFloatField(4, rect.size.height)
        }
    }

    private static func srgbToLinear(_ component: CGFloat) -> Float {
        let v = max(0.0, min(1.0, Double(component)))
        let linear = v <= 0.04045 ? (v / 12.92) : pow((v + 0.055) / 1.055, 2.4)
        return Float(linear)
    }

    public static func encodeResolvedColor(_ color: ChronoRGBA) -> Data {
        let lr = srgbToLinear(color.r)
        let lg = srgbToLinear(color.g)
        let lb = srgbToLinear(color.b)
        let op = Float(max(0.0, min(1.0, color.a)))
        return ChronoProtobufEncoder.encode { enc in
            enc.float32Field(1, lr, omitZero: true)
            enc.float32Field(2, lg, omitZero: true)
            enc.float32Field(3, lb, omitZero: true)
            if abs(op - 1.0) > 0.0001 {
                enc.float32Field(4, op, omitZero: false)
            }
        }
    }

    public static func encodeDisplayList(items: [Data]) -> Data {
        ChronoProtobufEncoder.encode { enc in
            for item in items {
                enc.dataField(1, item)
            }
        }
    }

    public static func encodeState(size: CGSize, rootItems: [Data]) -> Data {
        ChronoProtobufEncoder.encode { enc in
            enc.dataField(1, encodeSize(size))
            enc.dataField(2, encodeDisplayList(items: rootItems))
        }
    }

    public static func encodeGraphicsImageMessage(
        pngAttachmentIndex: Int,
        scale: CGFloat,
        pixelSize: CGSize
    ) -> Data {
        ChronoProtobufEncoder.encode { imgMsg in
            imgMsg.messageField(2) { cgImgMsg in
                cgImgMsg.varintField(1, UInt64(pngAttachmentIndex), omitZero: false)
            }
            imgMsg.cgFloatField(5, scale, omitZero: false)
            imgMsg.dataField(6, encodeSize(pixelSize))
        }
    }

    // MARK: Content Items (Image Tag 2, Color Tag 5, Backdrop Tag 11)

    /// Encodes a raster PNG attachment as `DisplayList.Content.Value.image(GraphicsImage)` (Content Tag 2).
    public static func encodeImageItem(
        pngAttachmentIndex: Int,
        scale: CGFloat,
        pixelSize: CGSize,
        frame: CGRect,
        identity: UInt32,
        seed: UInt16 = 1
    ) -> Data {
        let imgPayload = encodeGraphicsImageMessage(
            pngAttachmentIndex: pngAttachmentIndex,
            scale: scale,
            pixelSize: pixelSize
        )
        return ChronoProtobufEncoder.encode { itemEnc in
            itemEnc.messageField(1) { contentWrapper in
                contentWrapper.messageField(1) { contentVal in
                    contentVal.dataField(2, imgPayload, omitEmpty: false)
                }
                contentWrapper.varintField(2, UInt64(seed), omitZero: true)
            }
            itemEnc.dataField(3, encodeRect(frame))
            itemEnc.varintField(4, UInt64(identity), omitZero: true)
        }
    }

    /// Encodes a solid color rectangle as `DisplayList.Content.Value.color(Color.Resolved)` (Content Tag 5) with zero bitmap overhead.
    public static func encodeColorFillItem(
        color: ChronoRGBA,
        frame: CGRect,
        identity: UInt32,
        seed: UInt16 = 1
    ) -> Data {
        let resolved = encodeResolvedColor(color)
        return ChronoProtobufEncoder.encode { itemEnc in
            itemEnc.messageField(1) { contentWrapper in
                contentWrapper.messageField(1) { contentVal in
                    contentVal.dataField(5, resolved, omitEmpty: false)
                }
                contentWrapper.varintField(2, UInt64(seed), omitZero: true)
            }
            itemEnc.dataField(3, encodeRect(frame))
            itemEnc.varintField(4, UInt64(identity), omitZero: true)
        }
    }

    /// Encodes `DisplayList.Content.Value.backdrop(BackdropEffect)` (Content Tag 11), instantiating a live `CABackdropLayer` in the host renderer.
    public static func encodeBackdropItem(
        scale: Float = 0.5,
        tint: ChronoRGBA = ChronoRGBA(r: 1, g: 1, b: 1, a: 0.14),
        blurRadius: CGFloat = 16,
        blurIsOpaque: Bool = true,
        blurDither: Bool = true,
        saturation: Double = 1.6,
        frame: CGRect,
        identity: UInt32,
        seed: UInt16 = 1
    ) -> Data {
        let blurFilter = ChronoProtobufEncoder.encode { fEnc in
            fEnc.messageField(1) { blurMsg in
                blurMsg.cgFloatField(1, blurRadius)
                blurMsg.boolField(2, blurIsOpaque)
                blurMsg.boolField(3, blurDither)
            }
        }
        let satFilter = ChronoProtobufEncoder.encode { fEnc in
            fEnc.float64Field(7, saturation)
        }
        return ChronoProtobufEncoder.encode { itemEnc in
            itemEnc.messageField(1) { contentWrapper in
                contentWrapper.messageField(1) { contentVal in
                    contentVal.messageField(11) { backdropMsg in
                        backdropMsg.float32Field(1, scale, omitZero: true)
                        backdropMsg.dataField(2, encodeResolvedColor(tint), omitEmpty: false)
                        if blurRadius > 0.01 {
                            backdropMsg.dataField(3, blurFilter, omitEmpty: false)
                        }
                        if abs(saturation - 1.0) > 0.01 {
                            backdropMsg.dataField(3, satFilter, omitEmpty: false)
                        }
                    }
                }
                contentWrapper.varintField(2, UInt64(seed), omitZero: true)
            }
            itemEnc.dataField(3, encodeRect(frame))
            itemEnc.varintField(4, UInt64(identity), omitZero: true)
        }
    }

    // MARK: Effect Wrapper Helper

    private static func wrapEffectItem(
        effectValueBody: (inout ChronoProtobufEncoder) -> Void,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        ChronoProtobufEncoder.encode { itemEnc in
            itemEnc.messageField(2) { effectWrapper in
                effectWrapper.messageField(1, effectValueBody)
                effectWrapper.dataField(2, encodeDisplayList(items: childItems))
            }
            itemEnc.dataField(3, encodeRect(frame))
            itemEnc.varintField(4, UInt64(identity), omitZero: true)
        }
    }

    // MARK: Structural & Interactive Effects

    /// Encodes `DisplayList.Effect.compositingGroup` (Effect Tag 2).
    public static func encodeCompositingGroupItem(
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { $0.emptyField(2) },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `DisplayList.Effect.opacity(Float)` (Effect Tag 3).
    public static func encodeOpacityItem(
        opacity: Float,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { $0.float32Field(3, opacity, omitZero: false) },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `DisplayList.Effect.mask(DisplayList)` (Effect Tag 6).
    public static func encodeMaskItem(
        maskItems: [Data],
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(6) { maskMsg in
                    maskMsg.dataField(1, encodeDisplayList(items: maskItems))
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `DisplayList.Effect.properties` (Effect Tag 10), e.g., `archivesInteractiveControlsMask`.
    public static func encodePropertiesItem(
        mask: UInt8,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { $0.varintField(10, UInt64(mask), omitZero: false) },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `DisplayList.Effect.archivable` (Effect Tag 12), used for `SwiftUI.ArchivableLinkModifier`, `SwiftUI.ArchivableButtonAppIntentModifier`, and `WidgetKit.WidgetURLModifier`.
    public static func encodeArchivableModifierItem(
        factoryID: String,
        bplistAttachmentIndex: Int,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(12) { factoryMsg in
                    factoryMsg.stringField(1, factoryID)
                    factoryMsg.messageField(2) { dataMsg in
                        dataMsg.varintField(1, UInt64(bplistAttachmentIndex), omitZero: false)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes an anchor-centered scale transform via `DisplayList.Effect.transform(.affine)` (Effect Tag 7).
    public static func encodeScaleTransformItem(
        scaleX: CGFloat,
        scaleY: CGFloat,
        anchor: CGPoint = CGPoint(x: 0.5, y: 0.5),
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let tx = frame.size.width * anchor.x * (1.0 - scaleX)
        let ty = frame.size.height * anchor.y * (1.0 - scaleY)
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(7) { affine in
                    if scaleX != 1 { affine.cgFloatField(1, scaleX, omitZero: false) }
                    if scaleY != 1 { affine.cgFloatField(4, scaleY, omitZero: false) }
                    if tx != 0 { affine.cgFloatField(5, tx, omitZero: false) }
                    if ty != 0 { affine.cgFloatField(6, ty, omitZero: false) }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes the two branches selected by the archived button's isPressed value.
    public static func encodeInteractivePressStatesItem(
        normalItems: [Data],
        pressedItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        ChronoProtobufEncoder.encode { item in
            item.messageField(5) { states in
                for (key, items) in [(boolFalseStateHash, normalItems), (boolTrueStateHash, pressedItems)] {
                    states.messageField(1) { entry in
                        entry.messageField(1) { $0.dataField(1, key) }
                        entry.dataField(2, encodeDisplayList(items: items))
                    }
                }
            }
            item.dataField(3, encodeRect(frame))
            item.varintField(4, UInt64(identity))
        }
    }

    // MARK: Continuous 60/120fps Effect Animations (Effect Tag 11)

    /// Encodes a `CodableAnimation` Protobuf payload.
    ///
    /// When `spec.repeatForever == true` and `spec.autoreverses == false`, Tag 5 (`RepeatAnimation`) is emitted as a
    /// 0-byte length-delimited message (`0x2A 0x00`) so the host decodes `(repeatCount: nil, autoreverses: false)` for an infinite loop.
    public static func encodeCodableAnimation(_ spec: ChronoAnimationSpec) -> Data {
        ChronoProtobufEncoder.encode { animEnc in
            animEnc.messageField(1) { bezier in
                bezier.float64Field(1, max(0.05, spec.duration))
                if let cp = spec.curve.controlPoints {
                    bezier.messageField(2) { solver in
                        solver.float64Field(1, cp.c1x, omitZero: true)
                        solver.float64Field(2, cp.c1y, omitZero: true)
                        solver.float64Field(3, cp.c2x, omitZero: true)
                        solver.float64Field(4, cp.c2y, omitZero: true)
                    }
                }
            }
            if spec.delay > 0.001 {
                animEnc.float64Field(4, spec.delay)
            }
            if spec.repeatForever || spec.repeatCount != nil {
                animEnc.messageField(5) { rep in
                    if !spec.repeatForever, let rc = spec.repeatCount, rc > 0 {
                        rep.varintField(1, UInt64(rc), omitZero: true)
                    }
                    rep.boolField(2, spec.autoreverses, omitFalse: true)
                }
            }
        }
    }

    /// Encodes `CodableEffectAnimation.offset` (Effect Tag 11 -> Tag 1).
    public static func encodeOffsetAnimationItem(
        from: CGSize,
        to: CGSize,
        animation: ChronoAnimationSpec,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let animData = encodeCodableAnimation(animation)
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(11) { codableEffectAnim in
                    codableEffectAnim.messageField(1) { offsetAnim in
                        offsetAnim.messageField(1) { fromEffect in
                            if from != .zero {
                                fromEffect.dataField(1, encodeSize(from), omitEmpty: true)
                            }
                        }
                        offsetAnim.messageField(2) { toEffect in
                            if to != .zero {
                                toEffect.dataField(1, encodeSize(to), omitEmpty: true)
                            }
                        }
                        offsetAnim.dataField(3, animData, omitEmpty: false)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `CodableEffectAnimation.scale` (Effect Tag 11 -> Tag 2).
    public static func encodeScaleAnimationItem(
        fromScale: CGSize,
        toScale: CGSize,
        anchor: CGPoint = CGPoint(x: 0.5, y: 0.5),
        animation: ChronoAnimationSpec,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let animData = encodeCodableAnimation(animation)
        let isCenterAnchor = abs(anchor.x - 0.5) < 0.0001 && abs(anchor.y - 0.5) < 0.0001
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(11) { codableEffectAnim in
                    codableEffectAnim.messageField(2) { scaleAnim in
                        scaleAnim.messageField(1) { fromEffect in
                            if abs(fromScale.width - 1.0) > 0.0001 || abs(fromScale.height - 1.0) > 0.0001 {
                                fromEffect.dataField(1, encodeSize(fromScale), omitEmpty: false)
                            }
                            if !isCenterAnchor {
                                fromEffect.dataField(2, encodeUnitPoint(anchor), omitEmpty: false)
                            }
                        }
                        scaleAnim.messageField(2) { toEffect in
                            if abs(toScale.width - 1.0) > 0.0001 || abs(toScale.height - 1.0) > 0.0001 {
                                toEffect.dataField(1, encodeSize(toScale), omitEmpty: false)
                            }
                            if !isCenterAnchor {
                                toEffect.dataField(2, encodeUnitPoint(anchor), omitEmpty: false)
                            }
                        }
                        scaleAnim.dataField(3, animData, omitEmpty: false)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `CodableEffectAnimation.rotation` (Effect Tag 11 -> Tag 3).
    public static func encodeRotationAnimationItem(
        fromDegrees: Double,
        toDegrees: Double,
        anchor: CGPoint = CGPoint(x: 0.5, y: 0.5),
        animation: ChronoAnimationSpec,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let animData = encodeCodableAnimation(animation)
        let fromRad = fromDegrees * .pi / 180.0
        let toRad = toDegrees * .pi / 180.0
        let isCenterAnchor = abs(anchor.x - 0.5) < 0.0001 && abs(anchor.y - 0.5) < 0.0001
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(11) { codableEffectAnim in
                    codableEffectAnim.messageField(3) { rotAnim in
                        rotAnim.messageField(1) { fromEffect in
                            fromEffect.float64Field(1, fromRad, omitZero: true)
                            if !isCenterAnchor {
                                fromEffect.dataField(2, encodeUnitPoint(anchor), omitEmpty: false)
                            }
                        }
                        rotAnim.messageField(2) { toEffect in
                            toEffect.float64Field(1, toRad, omitZero: true)
                            if !isCenterAnchor {
                                toEffect.dataField(2, encodeUnitPoint(anchor), omitEmpty: false)
                            }
                        }
                        rotAnim.dataField(3, animData, omitEmpty: false)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `CodableEffectAnimation.opacity` (Effect Tag 11 -> Tag 4).
    public static func encodeOpacityAnimationItem(
        fromOpacity: Float,
        toOpacity: Float,
        animation: ChronoAnimationSpec,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let animData = encodeCodableAnimation(animation)
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(11) { codableEffectAnim in
                    codableEffectAnim.messageField(4) { opAnim in
                        opAnim.messageField(1) { fromEffect in
                            if abs(fromOpacity - 1.0) > 0.0001 {
                                fromEffect.float32Field(1, fromOpacity, omitZero: false)
                            }
                        }
                        opAnim.messageField(2) { toEffect in
                            if abs(toOpacity - 1.0) > 0.0001 {
                                toEffect.float32Field(1, toOpacity, omitZero: false)
                            }
                        }
                        opAnim.dataField(3, animData, omitEmpty: false)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    // MARK: CAFilter-Backed GraphicsFilter Operators (Effect Tag 9) & 3D Transform (Effect Tag 22)

    /// Encodes `GraphicsFilter.blur(BlurStyle)` (Effect Tag 9 -> Filter Tag 1).
    public static func encodeBlurFilterItem(
        radius: CGFloat,
        isOpaque: Bool = false,
        dither: Bool = false,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(9) { filterMsg in
                    filterMsg.messageField(1) { blurMsg in
                        blurMsg.cgFloatField(1, radius)
                        blurMsg.boolField(2, isOpaque)
                        blurMsg.boolField(3, dither)
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `GraphicsFilter.hueRotation(Angle)` (Effect Tag 9 -> Filter Tag 6).
    public static func encodeHueRotationFilterItem(
        degrees: Double,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let radians = degrees * .pi / 180.0
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(9) { filterMsg in
                    filterMsg.float64Field(6, radians)
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `GraphicsFilter.saturation(Double)` (Effect Tag 9 -> Filter Tag 7).
    public static func encodeSaturationFilterItem(
        saturation: Double,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(9) { filterMsg in
                    filterMsg.float64Field(7, saturation)
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `GraphicsFilter.variableBlur(VariableBlurStyle)` (Effect Tag 9 -> Filter Tag 18), driving progressive alpha-masked `CAFilter.variableBlur`.
    public static func encodeVariableBlurFilterItem(
        radius: CGFloat,
        isOpaque: Bool = false,
        dither: Bool = false,
        maskPNGAttachmentIndex: Int,
        maskScale: CGFloat,
        maskPixelSize: CGSize,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let maskImg = encodeGraphicsImageMessage(
            pngAttachmentIndex: maskPNGAttachmentIndex,
            scale: maskScale,
            pixelSize: maskPixelSize
        )
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(9) { filterMsg in
                    filterMsg.messageField(18) { varBlurMsg in
                        varBlurMsg.cgFloatField(1, radius)
                        varBlurMsg.boolField(2, isOpaque)
                        varBlurMsg.boolField(3, dither)
                        varBlurMsg.messageField(4) { maskMsg in
                            maskMsg.dataField(1, maskImg, omitEmpty: false)
                        }
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `GraphicsFilter.alphaThreshold` (Effect Tag 9 -> Filter Tag 21).
    /// Combine with `encodeCompositingGroupItem` + `encodeBlurFilterItem` over animated child layers to produce real-time liquid Metaballs.
    public static func encodeAlphaThresholdFilterItem(
        threshold: Float = 0.44,
        color: ChronoRGBA,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(9) { filterMsg in
                    filterMsg.messageField(21) { threshMsg in
                        threshMsg.dataField(1, encodeResolvedColor(color), omitEmpty: false)
                        if abs(threshold - 0.5) > 0.0001 {
                            threshMsg.float32Field(2, threshold, omitZero: false)
                        }
                    }
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }

    /// Encodes `DisplayList.Effect.rotation3D` (`_Rotation3DEffect.Data`, Effect Tag 22) with `CATransform3D` `m34` perspective foreshortening.
    public static func encodeRotation3DItem(
        angleDegrees: Double,
        axis: (x: Float, y: Float, z: Float),
        anchorInPoints: CGPoint,
        perspectiveDistance: CGFloat,
        childItems: [Data],
        frame: CGRect,
        identity: UInt32
    ) -> Data {
        let rad = angleDegrees * .pi / 180.0
        return wrapEffectItem(
            effectValueBody: { effectVal in
                effectVal.messageField(22) { r3d in
                    r3d.float64Field(1, rad, omitZero: true)
                    r3d.float32Field(2, axis.x, omitZero: true)
                    r3d.float32Field(3, axis.y, omitZero: true)
                    r3d.float32Field(4, axis.z, omitZero: true)
                    r3d.cgFloatField(5, anchorInPoints.x)
                    r3d.cgFloatField(6, anchorInPoints.y)
                    r3d.cgFloatField(8, perspectiveDistance)
                }
            },
            childItems: childItems,
            frame: frame,
            identity: identity
        )
    }
}
