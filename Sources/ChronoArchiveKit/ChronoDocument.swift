@_exported import ChronoArchiveCore
import CoreGraphics
import Foundation

// MARK: - ChronoColor

/// Dynamic light/dark adaptive hex color (`"#RRGGBB"` / `"#RRGGBBAA"` or `{"light": "#...", "dark": "#..."}`).
public struct ChronoColor: Codable, Sendable, Equatable, ExpressibleByStringLiteral {
    public var light: String
    public var dark: String?

    public init(light: String, dark: String? = nil) {
        self.light = light
        self.dark = dark
    }

    public init(stringLiteral value: String) {
        self.light = value
        self.dark = value
    }

    public static func solid(_ hex: String) -> ChronoColor {
        ChronoColor(light: hex, dark: hex)
    }

    private enum CodingKeys: String, CodingKey {
        case light
        case dark
    }

    public init(from decoder: any Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let rawHex = try? single.decode(String.self) {
            self.light = rawHex
            self.dark = nil
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.light = (try? c.decode(String.self, forKey: .light)) ?? "#64748B"
        self.dark = try? c.decodeIfPresent(String.self, forKey: .dark)
    }

    public func resolvedHex(isDark: Bool) -> String {
        if isDark, let dark, !dark.isEmpty {
            return dark
        }
        return light
    }

    public func rgba(isDark: Bool) -> ChronoRGBA {
        ChronoRGBA(hex: resolvedHex(isDark: isDark), fallback: ChronoRGBA(r: 0.45, g: 0.50, b: 0.58, a: 1.0))
    }

    public func cgColor(isDark: Bool) -> CGColor {
        let c = rgba(isDark: isDark)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        return CGColor(colorSpace: space, components: [c.r, c.g, c.b, c.a])!
    }
}

// MARK: - Typography & Vector Icon Styles

public enum ChronoFontWeight: String, Codable, Sendable, Equatable {
    case light
    case regular
    case medium
    case semibold
    case bold
    case heavy

    public init(from decoder: any Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?.lowercased() ?? "regular"
        switch raw {
        case "light", "thin", "ultralight": self = .light
        case "medium": self = .medium
        case "semibold", "demibold": self = .semibold
        case "bold": self = .bold
        case "heavy", "black": self = .heavy
        default: self = .regular
        }
    }
}

public enum ChronoFontDesign: String, Codable, Sendable, Equatable {
    case `default`
    case rounded
    case monospaced
    case serif

    public init(from decoder: any Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?.lowercased() ?? "default"
        switch raw {
        case "rounded": self = .rounded
        case "monospaced", "mono": self = .monospaced
        case "serif": self = .serif
        default: self = .default
        }
    }
}

public enum ChronoTextAlign: String, Codable, Sendable, Equatable {
    case left
    case center
    case right

    public init(from decoder: any Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?.lowercased() ?? "left"
        switch raw {
        case "center", "middle": self = .center
        case "right", "trailing", "end": self = .right
        default: self = .left
        }
    }
}

public enum ChronoSparklineStyle: String, Codable, Sendable, Equatable {
    case bars
    case line

    public init(from decoder: any Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?.lowercased() ?? "bars"
        self = raw == "line" ? .line : .bars
    }
}

public enum ChronoVectorIcon: String, Codable, Sendable, Equatable, CaseIterable {
    case sparkles
    case bolt
    case check
    case plus
    case heart
    case star
    case flame
    case clock
    case calendar
    case bell
    case mail
    case trophy
    case moon
    case refresh
    case play
    case cart
    case server
    case plane
    case qrcode
    case map

    public init(from decoder: any Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "sparkles"
        if let match = ChronoVectorIcon(rawValue: raw) {
            self = match
            return
        }
        switch raw {
        case "fire", "streak": self = .flame
        case "video", "join", "arrow": self = .play
        case "add": self = .plus
        case "done", "checkmark": self = .check
        case "email", "inbox", "envelope": self = .mail
        case "award", "win", "crown": self = .trophy
        case "night", "sleep": self = .moon
        case "reset", "reload", "sync": self = .refresh
        case "time", "timer": self = .clock
        case "date", "schedule": self = .calendar
        default: self = .sparkles
        }
    }
}

// MARK: - ChronoGradient

/// Linear gradient specification supporting adaptive light/dark color stops.
public struct ChronoGradient: Codable, Sendable, Equatable {
    public var colors: [ChronoColor]
    public var startX: Double
    public var startY: Double
    public var endX: Double
    public var endY: Double

    public init(
        colors: [ChronoColor],
        startX: Double = 0.0,
        startY: Double = 0.0,
        endX: Double = 1.0,
        endY: Double = 1.0
    ) {
        self.colors = colors
        self.startX = startX
        self.startY = startY
        self.endX = endX
        self.endY = endY
    }

    private enum CodingKeys: String, CodingKey {
        case colors, light, dark, startX, startY, endX, endY
    }

    public init(from decoder: any Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let hex = try? single.decode(String.self) {
            self.colors = [.solid(hex), .solid(hex)]
            self.startX = 0
            self.startY = 0
            self.endX = 1
            self.endY = 1
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let arr = try? c.decode([ChronoColor].self, forKey: .colors), !arr.isEmpty {
            self.colors = arr.count == 1 ? [arr[0], arr[0]] : arr
        } else if let light = try? c.decode(String.self, forKey: .light) {
            let dark = try? c.decodeIfPresent(String.self, forKey: .dark)
            let col = ChronoColor(light: light, dark: dark)
            self.colors = [col, col]
        } else {
            self.colors = [
                ChronoColor(light: "#FFFFFF", dark: "#111827"),
                ChronoColor(light: "#F8FAFC", dark: "#1E293B"),
            ]
        }
        self.startX = (try? c.decodeIfPresent(Double.self, forKey: .startX)) ?? 0.0
        self.startY = (try? c.decodeIfPresent(Double.self, forKey: .startY)) ?? 0.0
        self.endX = (try? c.decodeIfPresent(Double.self, forKey: .endX)) ?? 1.0
        self.endY = (try? c.decodeIfPresent(Double.self, forKey: .endY)) ?? 1.0
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(colors, forKey: .colors)
        try c.encode(startX, forKey: .startX)
        try c.encode(startY, forKey: .startY)
        try c.encode(endX, forKey: .endX)
        try c.encode(endY, forKey: .endY)
    }
}

// MARK: - ChronoNode

/// Declarative visual, interactive, filtered, or animated node inside a `ChronoTimelineEntry`.
public enum ChronoNode: Sendable, Equatable {
    public struct RoundedRectNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var cornerRadius: Double
        public var fill: ChronoColor?
        public var gradient: ChronoGradient?
        public var stroke: ChronoColor?
        public var lineWidth: Double?

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double,
            cornerRadius: Double = 12,
            fill: ChronoColor? = nil,
            gradient: ChronoGradient? = nil,
            stroke: ChronoColor? = nil,
            lineWidth: Double? = nil
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.cornerRadius = cornerRadius
            self.fill = fill
            self.gradient = gradient
            self.stroke = stroke
            self.lineWidth = lineWidth
        }

        private enum CodingKeys: String, CodingKey {
            case x, y, width, height, cornerRadius, fill, gradient, stroke, lineWidth
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            x = (try? c.decode(Double.self, forKey: .x)) ?? 0
            y = (try? c.decode(Double.self, forKey: .y)) ?? 0
            width = (try? c.decode(Double.self, forKey: .width)) ?? 100
            height = (try? c.decode(Double.self, forKey: .height)) ?? 40
            cornerRadius = (try? c.decodeIfPresent(Double.self, forKey: .cornerRadius)) ?? 12
            fill = try? c.decodeIfPresent(ChronoColor.self, forKey: .fill)
            gradient = try? c.decodeIfPresent(ChronoGradient.self, forKey: .gradient)
            stroke = try? c.decodeIfPresent(ChronoColor.self, forKey: .stroke)
            lineWidth = try? c.decodeIfPresent(Double.self, forKey: .lineWidth)
        }
    }

    public struct CircleNode: Codable, Sendable, Equatable {
        public var cx: Double
        public var cy: Double
        public var radius: Double
        public var fill: ChronoColor?
        public var stroke: ChronoColor?
        public var lineWidth: Double?

        public init(
            cx: Double,
            cy: Double,
            radius: Double,
            fill: ChronoColor? = nil,
            stroke: ChronoColor? = nil,
            lineWidth: Double? = nil
        ) {
            self.cx = cx
            self.cy = cy
            self.radius = radius
            self.fill = fill
            self.stroke = stroke
            self.lineWidth = lineWidth
        }
    }

    public struct TextNode: Codable, Sendable, Equatable {
        public var text: String
        public var x: Double
        public var y: Double
        public var fontSize: Double
        public var weight: ChronoFontWeight?
        public var design: ChronoFontDesign?
        public var align: ChronoTextAlign?
        public var color: ChronoColor
        public var maxWidth: Double?
        public var maxLines: Int?
        public var lineSpacing: Double?

        public init(
            text: String,
            x: Double,
            y: Double,
            fontSize: Double = 14,
            weight: ChronoFontWeight? = .regular,
            design: ChronoFontDesign? = nil,
            align: ChronoTextAlign? = .left,
            color: ChronoColor = ChronoColor(light: "#0F172A", dark: "#F8FAFC"),
            maxWidth: Double? = nil,
            maxLines: Int? = nil,
            lineSpacing: Double? = nil
        ) {
            self.text = text
            self.x = x
            self.y = y
            self.fontSize = fontSize
            self.weight = weight
            self.design = design
            self.align = align
            self.color = color
            self.maxWidth = maxWidth
            self.maxLines = maxLines
            self.lineSpacing = lineSpacing
        }

        private enum CodingKeys: String, CodingKey {
            case text, x, y, fontSize, weight, design, align, color, maxWidth, maxLines, lineSpacing
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            text = (try? c.decode(String.self, forKey: .text)) ?? ""
            x = (try? c.decode(Double.self, forKey: .x)) ?? 16
            y = (try? c.decode(Double.self, forKey: .y)) ?? 16
            fontSize = (try? c.decode(Double.self, forKey: .fontSize)) ?? 14
            weight = try? c.decodeIfPresent(ChronoFontWeight.self, forKey: .weight)
            design = try? c.decodeIfPresent(ChronoFontDesign.self, forKey: .design)
            align = try? c.decodeIfPresent(ChronoTextAlign.self, forKey: .align)
            color = (try? c.decode(ChronoColor.self, forKey: .color)) ?? ChronoColor(light: "#0F172A", dark: "#F8FAFC")
            maxWidth = try? c.decodeIfPresent(Double.self, forKey: .maxWidth)
            maxLines = try? c.decodeIfPresent(Int.self, forKey: .maxLines)
            lineSpacing = try? c.decodeIfPresent(Double.self, forKey: .lineSpacing)
        }
    }

    public struct BadgeNode: Codable, Sendable, Equatable {
        public var text: String
        public var icon: ChronoVectorIcon?
        public var x: Double
        public var y: Double
        public var height: Double
        public var fontSize: Double
        public var background: ChronoColor
        public var foreground: ChronoColor

        public init(
            text: String,
            icon: ChronoVectorIcon? = nil,
            x: Double,
            y: Double,
            height: Double = 22,
            fontSize: Double = 10.5,
            background: ChronoColor,
            foreground: ChronoColor
        ) {
            self.text = text
            self.icon = icon
            self.x = x
            self.y = y
            self.height = height
            self.fontSize = fontSize
            self.background = background
            self.foreground = foreground
        }

        private enum CodingKeys: String, CodingKey {
            case text, icon, x, y, height, fontSize, background, foreground
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            text = (try? c.decode(String.self, forKey: .text)) ?? "Badge"
            icon = try? c.decodeIfPresent(ChronoVectorIcon.self, forKey: .icon)
            x = (try? c.decode(Double.self, forKey: .x)) ?? 16
            y = (try? c.decode(Double.self, forKey: .y)) ?? 14
            height = (try? c.decodeIfPresent(Double.self, forKey: .height)) ?? 22
            fontSize = (try? c.decodeIfPresent(Double.self, forKey: .fontSize)) ?? 10.5
            background = (try? c.decode(ChronoColor.self, forKey: .background)) ?? .solid("#EEF2FF")
            foreground = (try? c.decode(ChronoColor.self, forKey: .foreground)) ?? .solid("#4338CA")
        }
    }

    public struct ProgressBarNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var progress: Double
        public var stateKey: String?
        public var maxValue: Double?
        public var trackColor: ChronoColor
        public var fillColor: ChronoColor

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double = 8,
            progress: Double = 0.5,
            stateKey: String? = nil,
            maxValue: Double? = nil,
            trackColor: ChronoColor = ChronoColor(light: "#E2E8F0", dark: "#334155"),
            fillColor: ChronoColor = .solid("#3B82F6")
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.progress = progress
            self.stateKey = stateKey
            self.maxValue = maxValue
            self.trackColor = trackColor
            self.fillColor = fillColor
        }
    }

    public struct RingGaugeNode: Codable, Sendable, Equatable {
        public var cx: Double
        public var cy: Double
        public var radius: Double
        public var lineWidth: Double
        public var progress: Double
        public var stateKey: String?
        public var maxValue: Double?
        public var trackColor: ChronoColor
        public var strokeColor: ChronoColor
        public var valueText: String?
        public var labelText: String?
        public var textColor: ChronoColor?

        public init(
            cx: Double,
            cy: Double,
            radius: Double,
            lineWidth: Double = 7,
            progress: Double = 0.65,
            stateKey: String? = nil,
            maxValue: Double? = nil,
            trackColor: ChronoColor = ChronoColor(light: "#E2E8F0", dark: "#334155"),
            strokeColor: ChronoColor = .solid("#6366F1"),
            valueText: String? = nil,
            labelText: String? = nil,
            textColor: ChronoColor? = nil
        ) {
            self.cx = cx
            self.cy = cy
            self.radius = radius
            self.lineWidth = lineWidth
            self.progress = progress
            self.stateKey = stateKey
            self.maxValue = maxValue
            self.trackColor = trackColor
            self.strokeColor = strokeColor
            self.valueText = valueText
            self.labelText = labelText
            self.textColor = textColor
        }
    }

    public struct SparklineNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var values: [Double]
        public var style: ChronoSparklineStyle?
        public var color: ChronoColor

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double,
            values: [Double],
            style: ChronoSparklineStyle? = .bars,
            color: ChronoColor
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.values = values
            self.style = style
            self.color = color
        }
    }

    public struct AirmailStripeNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var primaryColor: ChronoColor
        public var secondaryColor: ChronoColor

        public init(
            x: Double = 0,
            y: Double = 0,
            width: Double = 338,
            height: Double = 6,
            primaryColor: ChronoColor = .solid("#DC2626"),
            secondaryColor: ChronoColor = .solid("#2563EB")
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.primaryColor = primaryColor
            self.secondaryColor = secondaryColor
        }
    }

    /// Interactive button compiled to `SwiftUI.ArchivableLinkModifier` (or `SwiftUI.ArchivableButtonAppIntentModifier`
    /// when `appIntent` matches a template intent), optionally emitting dual-state `Item.states` press scaling via `pressScale`.
    public struct LinkButtonNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var cornerRadius: Double
        public var label: String
        public var icon: ChronoVectorIcon?
        public var fontSize: Double
        public var background: ChronoColor
        public var foreground: ChronoColor
        public var borderColor: ChronoColor?
        public var url: String
        public var pressScale: Double?
        public var appIntent: String?

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double = 30,
            cornerRadius: Double = 15,
            label: String,
            icon: ChronoVectorIcon? = nil,
            fontSize: Double = 11.5,
            background: ChronoColor = .solid("#0F172A"),
            foreground: ChronoColor = .solid("#FFFFFF"),
            borderColor: ChronoColor? = nil,
            url: String,
            pressScale: Double? = nil,
            appIntent: String? = nil
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.cornerRadius = cornerRadius
            self.label = label
            self.icon = icon
            self.fontSize = fontSize
            self.background = background
            self.foreground = foreground
            self.borderColor = borderColor
            self.url = url
            self.pressScale = pressScale
            self.appIntent = appIntent
        }

        private enum CodingKeys: String, CodingKey {
            case x, y, width, height, cornerRadius, label, icon, fontSize, background, foreground, borderColor, url
            case pressScale, appIntent
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            x = (try? c.decode(Double.self, forKey: .x)) ?? 16
            y = (try? c.decode(Double.self, forKey: .y)) ?? 114
            width = (try? c.decode(Double.self, forKey: .width)) ?? 120
            height = (try? c.decodeIfPresent(Double.self, forKey: .height)) ?? 30
            cornerRadius = (try? c.decodeIfPresent(Double.self, forKey: .cornerRadius)) ?? (height * 0.5)
            label = (try? c.decode(String.self, forKey: .label)) ?? "Action"
            icon = try? c.decodeIfPresent(ChronoVectorIcon.self, forKey: .icon)
            fontSize = (try? c.decodeIfPresent(Double.self, forKey: .fontSize)) ?? 11.5
            background = (try? c.decode(ChronoColor.self, forKey: .background)) ?? .solid("#0F172A")
            foreground = (try? c.decode(ChronoColor.self, forKey: .foreground)) ?? .solid("#FFFFFF")
            borderColor = try? c.decodeIfPresent(ChronoColor.self, forKey: .borderColor)
            url = (try? c.decode(String.self, forKey: .url)) ?? "chronoarchive://action"
            pressScale = try? c.decodeIfPresent(Double.self, forKey: .pressScale)
            appIntent = try? c.decodeIfPresent(String.self, forKey: .appIntent)
        }

        /// Returns a sanitized press scale when finite, strictly positive, and materially different from `1.0`.
        public var effectivePressScale: Double? {
            guard let pressScale, pressScale.isFinite, pressScale > 0, abs(pressScale - 1.0) > 0.0001 else {
                return nil
            }
            return pressScale
        }
    }

    public struct OffsetAnimSpec: Codable, Sendable, Equatable {
        public var fromX: Double
        public var fromY: Double
        public var toX: Double
        public var toY: Double
        public var duration: Double
        public var easeInOut: Bool
        public var autoreverses: Bool
        public var repeatForever: Bool
        public var delay: Double

        public init(
            fromX: Double = 0,
            fromY: Double = 0,
            toX: Double = 0,
            toY: Double = 0,
            duration: Double = 2.0,
            easeInOut: Bool = true,
            autoreverses: Bool = true,
            repeatForever: Bool = true,
            delay: Double = 0
        ) {
            self.fromX = fromX
            self.fromY = fromY
            self.toX = toX
            self.toY = toY
            self.duration = duration
            self.easeInOut = easeInOut
            self.autoreverses = autoreverses
            self.repeatForever = repeatForever
            self.delay = delay
        }

        public var coreAnimationSpec: ChronoAnimationSpec {
            ChronoAnimationSpec(
                duration: duration,
                curve: easeInOut ? .easeInOut : .linear,
                delay: delay,
                repeatForever: repeatForever,
                repeatCount: repeatForever ? nil : 1,
                autoreverses: autoreverses
            )
        }
    }

    public struct ScaleAnimSpec: Codable, Sendable, Equatable {
        public var fromScale: Double
        public var toScale: Double
        public var fromScaleX: Double?
        public var fromScaleY: Double?
        public var toScaleX: Double?
        public var toScaleY: Double?
        public var anchorX: Double
        public var anchorY: Double
        public var duration: Double
        public var easeInOut: Bool
        public var autoreverses: Bool
        public var repeatForever: Bool
        public var delay: Double

        public var resolvedFromScaleX: Double { fromScaleX ?? fromScale }
        public var resolvedFromScaleY: Double { fromScaleY ?? fromScale }
        public var resolvedToScaleX: Double { toScaleX ?? toScale }
        public var resolvedToScaleY: Double { toScaleY ?? toScale }

        public init(
            fromScale: Double = 0.92,
            toScale: Double = 1.08,
            anchorX: Double = 0.5,
            anchorY: Double = 0.5,
            duration: Double = 1.8,
            easeInOut: Bool = true,
            autoreverses: Bool = true,
            repeatForever: Bool = true,
            delay: Double = 0
        ) {
            self.fromScale = fromScale
            self.toScale = toScale
            self.fromScaleX = nil
            self.fromScaleY = nil
            self.toScaleX = nil
            self.toScaleY = nil
            self.anchorX = anchorX
            self.anchorY = anchorY
            self.duration = duration
            self.easeInOut = easeInOut
            self.autoreverses = autoreverses
            self.repeatForever = repeatForever
            self.delay = delay
        }

        public init(
            fromScaleX: Double,
            fromScaleY: Double,
            toScaleX: Double,
            toScaleY: Double,
            anchorX: Double = 0.5,
            anchorY: Double = 0.5,
            duration: Double = 1.8,
            easeInOut: Bool = true,
            autoreverses: Bool = true,
            repeatForever: Bool = true,
            delay: Double = 0
        ) {
            self.fromScale = (fromScaleX + fromScaleY) * 0.5
            self.toScale = (toScaleX + toScaleY) * 0.5
            self.fromScaleX = fromScaleX
            self.fromScaleY = fromScaleY
            self.toScaleX = toScaleX
            self.toScaleY = toScaleY
            self.anchorX = anchorX
            self.anchorY = anchorY
            self.duration = duration
            self.easeInOut = easeInOut
            self.autoreverses = autoreverses
            self.repeatForever = repeatForever
            self.delay = delay
        }

        private enum CodingKeys: String, CodingKey {
            case fromScale, toScale, fromScaleX, fromScaleY, toScaleX, toScaleY
            case anchorX, anchorY, duration, easeInOut, autoreverses, repeatForever, delay
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            fromScaleX = try? c.decodeIfPresent(Double.self, forKey: .fromScaleX)
            fromScaleY = try? c.decodeIfPresent(Double.self, forKey: .fromScaleY)
            toScaleX = try? c.decodeIfPresent(Double.self, forKey: .toScaleX)
            toScaleY = try? c.decodeIfPresent(Double.self, forKey: .toScaleY)
            fromScale = (try? c.decodeIfPresent(Double.self, forKey: .fromScale))
                ?? ((fromScaleX ?? 0.92) + (fromScaleY ?? 0.92)) * 0.5
            toScale = (try? c.decodeIfPresent(Double.self, forKey: .toScale))
                ?? ((toScaleX ?? 1.08) + (toScaleY ?? 1.08)) * 0.5
            anchorX = (try? c.decodeIfPresent(Double.self, forKey: .anchorX)) ?? 0.5
            anchorY = (try? c.decodeIfPresent(Double.self, forKey: .anchorY)) ?? 0.5
            duration = (try? c.decodeIfPresent(Double.self, forKey: .duration)) ?? 1.8
            easeInOut = (try? c.decodeIfPresent(Bool.self, forKey: .easeInOut)) ?? true
            autoreverses = (try? c.decodeIfPresent(Bool.self, forKey: .autoreverses)) ?? true
            repeatForever = (try? c.decodeIfPresent(Bool.self, forKey: .repeatForever)) ?? true
            delay = (try? c.decodeIfPresent(Double.self, forKey: .delay)) ?? 0
        }

        public var coreAnimationSpec: ChronoAnimationSpec {
            ChronoAnimationSpec(
                duration: duration,
                curve: easeInOut ? .easeInOut : .linear,
                delay: delay,
                repeatForever: repeatForever,
                repeatCount: repeatForever ? nil : 1,
                autoreverses: autoreverses
            )
        }
    }

    public struct RotationAnimSpec: Codable, Sendable, Equatable {
        public var fromDegrees: Double
        public var toDegrees: Double
        public var anchorX: Double
        public var anchorY: Double
        public var duration: Double
        public var easeInOut: Bool
        public var autoreverses: Bool
        public var repeatForever: Bool
        public var delay: Double

        public init(
            fromDegrees: Double = 0,
            toDegrees: Double = 360,
            anchorX: Double = 0.5,
            anchorY: Double = 0.5,
            duration: Double = 6.0,
            easeInOut: Bool = false,
            autoreverses: Bool = false,
            repeatForever: Bool = true,
            delay: Double = 0
        ) {
            self.fromDegrees = fromDegrees
            self.toDegrees = toDegrees
            self.anchorX = anchorX
            self.anchorY = anchorY
            self.duration = duration
            self.easeInOut = easeInOut
            self.autoreverses = autoreverses
            self.repeatForever = repeatForever
            self.delay = delay
        }

        public var coreAnimationSpec: ChronoAnimationSpec {
            ChronoAnimationSpec(
                duration: duration,
                curve: easeInOut ? .easeInOut : .linear,
                delay: delay,
                repeatForever: repeatForever,
                repeatCount: repeatForever ? nil : 1,
                autoreverses: autoreverses
            )
        }
    }

    public struct OpacityAnimSpec: Codable, Sendable, Equatable {
        public var fromOpacity: Double
        public var toOpacity: Double
        public var duration: Double
        public var easeInOut: Bool
        public var autoreverses: Bool
        public var repeatForever: Bool
        public var delay: Double

        public init(
            fromOpacity: Double = 0.3,
            toOpacity: Double = 1.0,
            duration: Double = 1.6,
            easeInOut: Bool = true,
            autoreverses: Bool = true,
            repeatForever: Bool = true,
            delay: Double = 0
        ) {
            self.fromOpacity = fromOpacity
            self.toOpacity = toOpacity
            self.duration = duration
            self.easeInOut = easeInOut
            self.autoreverses = autoreverses
            self.repeatForever = repeatForever
            self.delay = delay
        }

        public var coreAnimationSpec: ChronoAnimationSpec {
            ChronoAnimationSpec(
                duration: duration,
                curve: easeInOut ? .easeInOut : .linear,
                delay: delay,
                repeatForever: repeatForever,
                repeatCount: repeatForever ? nil : 1,
                autoreverses: autoreverses
            )
        }
    }

    public enum VariableBlurDirection: String, Codable, Sendable, Equatable {
        case topToBottom
        case bottomToTop
        case leftToRight
        case radial
    }

    public struct VariableBlurSpec: Codable, Sendable, Equatable {
        public var radius: Double
        public var direction: VariableBlurDirection
        /// Whether edge weights are normalized to keep blurred boundaries opaque (`CAFilter` `inputNormalizeEdges`).
        public var isOpaque: Bool
        /// Whether dithering is enabled on the blur output (`CAFilter` `inputDither`).
        public var dither: Bool

        public init(
            radius: Double = 14,
            direction: VariableBlurDirection = .topToBottom,
            isOpaque: Bool = false,
            dither: Bool = false
        ) {
            self.radius = radius
            self.direction = direction
            self.isOpaque = isOpaque
            self.dither = dither
        }
    }

    public struct AlphaThresholdSpec: Codable, Sendable, Equatable {
        public var threshold: Double
        public var color: ChronoColor

        public init(threshold: Double = 0.44, color: ChronoColor) {
            self.threshold = threshold
            self.color = color
        }
    }

    public struct Rotation3DSpec: Codable, Sendable, Equatable {
        public var angleDegrees: Double
        public var axisX: Double
        public var axisY: Double
        public var axisZ: Double
        public var perspective: Double

        public init(
            angleDegrees: Double = -20,
            axisX: Double = 0.25,
            axisY: Double = 1.0,
            axisZ: Double = 0.0,
            perspective: Double = 0.85
        ) {
            self.angleDegrees = angleDegrees
            self.axisX = axisX
            self.axisY = axisY
            self.axisZ = axisZ
            self.perspective = perspective
        }
    }

    /// Subtree container applying CoreAnimation `EffectAnimator` loops, `CAFilter` passes, masks, or 3D perspective transforms.
    /// Child node coordinates inside `children` are local to `(x, y)`.
    public struct EffectGroupNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var clipCornerRadius: Double?
        public var compositingGroup: Bool?
        public var blurRadius: Double?
        /// Whether Gaussian blur normalizes edge weights to stay opaque within the group bounds (`CAFilter` `inputNormalizeEdges`).
        public var blurIsOpaque: Bool?
        /// Whether dithering is enabled on the Gaussian blur output (`CAFilter` `inputDither`).
        public var blurDither: Bool?
        public var variableBlur: VariableBlurSpec?
        public var alphaThreshold: AlphaThresholdSpec?
        public var rotation3D: Rotation3DSpec?
        public var offsetAnimation: OffsetAnimSpec?
        public var scaleAnimation: ScaleAnimSpec?
        public var rotationAnimation: RotationAnimSpec?
        public var opacityAnimation: OpacityAnimSpec?
        public var children: [ChronoNode]

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double,
            clipCornerRadius: Double? = nil,
            compositingGroup: Bool? = nil,
            blurRadius: Double? = nil,
            blurIsOpaque: Bool? = nil,
            blurDither: Bool? = nil,
            variableBlur: VariableBlurSpec? = nil,
            alphaThreshold: AlphaThresholdSpec? = nil,
            rotation3D: Rotation3DSpec? = nil,
            offsetAnimation: OffsetAnimSpec? = nil,
            scaleAnimation: ScaleAnimSpec? = nil,
            rotationAnimation: RotationAnimSpec? = nil,
            opacityAnimation: OpacityAnimSpec? = nil,
            children: [ChronoNode]
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.clipCornerRadius = clipCornerRadius
            self.compositingGroup = compositingGroup
            self.blurRadius = blurRadius
            self.blurIsOpaque = blurIsOpaque
            self.blurDither = blurDither
            self.variableBlur = variableBlur
            self.alphaThreshold = alphaThreshold
            self.rotation3D = rotation3D
            self.offsetAnimation = offsetAnimation
            self.scaleAnimation = scaleAnimation
            self.rotationAnimation = rotationAnimation
            self.opacityAnimation = opacityAnimation
            self.children = children
        }
    }

    /// Frosted glass card compiled to a live `CABackdropLayer` (`DisplayList.Content.Value.backdrop`).
    public struct BackdropGlassNode: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var cornerRadius: Double
        public var blurRadius: Double
        /// Whether the backdrop Gaussian blur normalizes edge weights to stay opaque up to the card border (`CAFilter` `inputNormalizeEdges`), matching SwiftUI materials.
        public var blurIsOpaque: Bool
        /// Whether dithering is enabled on the backdrop Gaussian blur (`CAFilter` `inputDither`), matching SwiftUI materials.
        public var blurDither: Bool
        public var saturation: Double
        public var tint: ChronoColor
        public var borderColor: ChronoColor?

        public init(
            x: Double,
            y: Double,
            width: Double,
            height: Double,
            cornerRadius: Double = 18,
            blurRadius: Double = 16,
            blurIsOpaque: Bool = true,
            blurDither: Bool = true,
            saturation: Double = 1.6,
            tint: ChronoColor = .solid("#FFFFFF30"),
            borderColor: ChronoColor? = .solid("#FFFFFF70")
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.cornerRadius = cornerRadius
            self.blurRadius = blurRadius
            self.blurIsOpaque = blurIsOpaque
            self.blurDither = blurDither
            self.saturation = saturation
            self.tint = tint
            self.borderColor = borderColor
        }
    }

    case roundedRect(RoundedRectNode)
    case circle(CircleNode)
    case text(TextNode)
    case badge(BadgeNode)
    case progressBar(ProgressBarNode)
    case ringGauge(RingGaugeNode)
    case sparkline(SparklineNode)
    case airmailStripe(AirmailStripeNode)
    case linkButton(LinkButtonNode)
    case effectGroup(EffectGroupNode)
    case backdropGlass(BackdropGlassNode)

    public func scaled(sx: Double, sy: Double) -> ChronoNode {
        guard abs(sx - 1.0) > 0.001 || abs(sy - 1.0) > 0.001 else { return self }
        let su = min(sx, sy)
        switch self {
        case .roundedRect(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            n.cornerRadius *= su
            if let lw = n.lineWidth { n.lineWidth = lw * su }
            return .roundedRect(n)
        case .circle(var n):
            n.cx *= sx; n.cy *= sy; n.radius *= su
            if let lw = n.lineWidth { n.lineWidth = lw * su }
            return .circle(n)
        case .text(var n):
            n.x *= sx; n.y *= sy; n.fontSize *= su
            if let mw = n.maxWidth { n.maxWidth = mw * sx }
            if let ls = n.lineSpacing { n.lineSpacing = ls * sy }
            return .text(n)
        case .badge(var n):
            n.x *= sx; n.y *= sy; n.height *= sy; n.fontSize *= su
            return .badge(n)
        case .progressBar(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            return .progressBar(n)
        case .ringGauge(var n):
            n.cx *= sx; n.cy *= sy; n.radius *= su; n.lineWidth *= su
            return .ringGauge(n)
        case .sparkline(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            return .sparkline(n)
        case .airmailStripe(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            return .airmailStripe(n)
        case .linkButton(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            n.cornerRadius *= su; n.fontSize *= su
            return .linkButton(n)
        case .effectGroup(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            if let cr = n.clipCornerRadius { n.clipCornerRadius = cr * su }
            if let br = n.blurRadius { n.blurRadius = br * su }
            if var vb = n.variableBlur { vb.radius *= su; n.variableBlur = vb }
            if var oa = n.offsetAnimation {
                oa.fromX *= sx; oa.fromY *= sy; oa.toX *= sx; oa.toY *= sy
                n.offsetAnimation = oa
            }
            n.children = n.children.map { $0.scaled(sx: sx, sy: sy) }
            return .effectGroup(n)
        case .backdropGlass(var n):
            n.x *= sx; n.y *= sy; n.width *= sx; n.height *= sy
            n.cornerRadius *= su; n.blurRadius *= su
            return .backdropGlass(n)
        }
    }

    public func translated(dx: Double, dy: Double) -> ChronoNode {
        switch self {
        case .roundedRect(var n):
            n.x += dx; n.y += dy
            return .roundedRect(n)
        case .circle(var n):
            n.cx += dx; n.cy += dy
            return .circle(n)
        case .text(var n):
            n.x += dx; n.y += dy
            return .text(n)
        case .badge(var n):
            n.x += dx; n.y += dy
            return .badge(n)
        case .progressBar(var n):
            n.x += dx; n.y += dy
            return .progressBar(n)
        case .ringGauge(var n):
            n.cx += dx; n.cy += dy
            return .ringGauge(n)
        case .sparkline(var n):
            n.x += dx; n.y += dy
            return .sparkline(n)
        case .airmailStripe(var n):
            n.x += dx; n.y += dy
            return .airmailStripe(n)
        case .linkButton(var n):
            n.x += dx; n.y += dy
            return .linkButton(n)
        case .effectGroup(var n):
            n.x += dx; n.y += dy
            return .effectGroup(n)
        case .backdropGlass(var n):
            n.x += dx; n.y += dy
            return .backdropGlass(n)
        }
    }

    public func resolvingVariables(_ vars: [String: Int], widgetID: String) -> ChronoNode {
        func sub(_ raw: String) -> String {
            var out = raw.replacingOccurrences(of: "{{id}}", with: widgetID)
            for (k, v) in vars {
                out = out.replacingOccurrences(of: "{{\(k)}}", with: "\(v)")
            }
            return out
        }

        switch self {
        case .text(var n):
            n.text = sub(n.text)
            return .text(n)
        case .badge(var n):
            n.text = sub(n.text)
            return .badge(n)
        case .progressBar(var n):
            if let key = n.stateKey, let v = vars[key] {
                let denom = max(1.0, n.maxValue ?? 100.0)
                n.progress = max(0.0, min(1.0, Double(v) / denom))
            }
            return .progressBar(n)
        case .ringGauge(var n):
            if let key = n.stateKey, let v = vars[key] {
                let denom = max(1.0, n.maxValue ?? 100.0)
                n.progress = max(0.0, min(1.0, Double(v) / denom))
            }
            if let vt = n.valueText { n.valueText = sub(vt) }
            if let lt = n.labelText { n.labelText = sub(lt) }
            return .ringGauge(n)
        case .linkButton(var n):
            n.label = sub(n.label)
            n.url = sub(n.url)
            return .linkButton(n)
        case .effectGroup(var n):
            n.children = n.children.map { $0.resolvingVariables(vars, widgetID: widgetID) }
            return .effectGroup(n)
        default:
            return self
        }
    }
}

extension ChronoNode: Codable {
    private enum TypeKey: String, CodingKey {
        case type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: TypeKey.self)
        let rawKind = (try? container.decode(String.self, forKey: .type)) ?? "text"
        switch rawKind {
        case "roundedRect", "rect", "box", "card":
            self = .roundedRect(try RoundedRectNode(from: decoder))
        case "circle", "dot":
            self = .circle(try CircleNode(from: decoder))
        case "text", "label":
            self = .text(try TextNode(from: decoder))
        case "badge", "pill", "tag":
            self = .badge(try BadgeNode(from: decoder))
        case "progressBar", "progress":
            self = .progressBar(try ProgressBarNode(from: decoder))
        case "ringGauge", "ring":
            self = .ringGauge(try RingGaugeNode(from: decoder))
        case "sparkline", "chart":
            self = .sparkline(try SparklineNode(from: decoder))
        case "airmailStripe", "stripe":
            self = .airmailStripe(try AirmailStripeNode(from: decoder))
        case "linkButton", "button", "cta":
            self = .linkButton(try LinkButtonNode(from: decoder))
        case "effectGroup", "animatedGroup", "filterGroup":
            self = .effectGroup(try EffectGroupNode(from: decoder))
        case "backdropGlass", "backdrop":
            self = .backdropGlass(try BackdropGlassNode(from: decoder))
        default:
            self = .text(try TextNode(from: decoder))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: TypeKey.self)
        switch self {
        case .roundedRect(let n):
            try container.encode("roundedRect", forKey: .type)
            try n.encode(to: encoder)
        case .circle(let n):
            try container.encode("circle", forKey: .type)
            try n.encode(to: encoder)
        case .text(let n):
            try container.encode("text", forKey: .type)
            try n.encode(to: encoder)
        case .badge(let n):
            try container.encode("badge", forKey: .type)
            try n.encode(to: encoder)
        case .progressBar(let n):
            try container.encode("progressBar", forKey: .type)
            try n.encode(to: encoder)
        case .ringGauge(let n):
            try container.encode("ringGauge", forKey: .type)
            try n.encode(to: encoder)
        case .sparkline(let n):
            try container.encode("sparkline", forKey: .type)
            try n.encode(to: encoder)
        case .airmailStripe(let n):
            try container.encode("airmailStripe", forKey: .type)
            try n.encode(to: encoder)
        case .linkButton(let n):
            try container.encode("linkButton", forKey: .type)
            try n.encode(to: encoder)
        case .effectGroup(let n):
            try container.encode("effectGroup", forKey: .type)
            try n.encode(to: encoder)
        case .backdropGlass(let n):
            try container.encode("backdropGlass", forKey: .type)
            try n.encode(to: encoder)
        }
    }
}

// MARK: - Live Activity Multi-Surface Specification

/// Node layout and optional custom point dimensions for a single Live Activity presentation surface.
public struct ChronoLiveActivitySurfaceSpec: Codable, Sendable, Equatable {
    public var width: Double?
    public var height: Double?
    public var background: ChronoGradient?
    public var nodes: [ChronoNode]

    public init(
        width: Double? = nil,
        height: Double? = nil,
        background: ChronoGradient? = nil,
        nodes: [ChronoNode]
    ) {
        self.width = width
        self.height = height
        self.background = background
        self.nodes = nodes
    }

    private enum CodingKeys: String, CodingKey {
        case width, height, designWidth, designHeight, background, nodes
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        width = (try? c.decodeIfPresent(Double.self, forKey: .width))
            ?? (try? c.decodeIfPresent(Double.self, forKey: .designWidth))
        height = (try? c.decodeIfPresent(Double.self, forKey: .height))
            ?? (try? c.decodeIfPresent(Double.self, forKey: .designHeight))
        background = try? c.decodeIfPresent(ChronoGradient.self, forKey: .background)
        nodes = (try? c.decode([ChronoNode].self, forKey: .nodes)) ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(width, forKey: .width)
        try c.encodeIfPresent(height, forKey: .height)
        try c.encodeIfPresent(background, forKey: .background)
        try c.encode(nodes, forKey: .nodes)
    }
}

/// Optional multi-surface Lock Screen Banner, Smart Stack, and Dynamic Island specification attached to a `ChronoDocument`.
public struct ChronoLiveActivitySpec: Codable, Sendable, Equatable {
    public var activityURL: String?
    public var keyColor: ChronoColor?
    public var banner: ChronoLiveActivitySurfaceSpec?
    public var expanded: ChronoLiveActivitySurfaceSpec?
    public var compactLeading: ChronoLiveActivitySurfaceSpec?
    public var compactTrailing: ChronoLiveActivitySurfaceSpec?
    public var minimal: ChronoLiveActivitySurfaceSpec?
    public var small: ChronoLiveActivitySurfaceSpec?

    public init(
        activityURL: String? = nil,
        keyColor: ChronoColor? = nil,
        banner: ChronoLiveActivitySurfaceSpec? = nil,
        expanded: ChronoLiveActivitySurfaceSpec? = nil,
        compactLeading: ChronoLiveActivitySurfaceSpec? = nil,
        compactTrailing: ChronoLiveActivitySurfaceSpec? = nil,
        minimal: ChronoLiveActivitySurfaceSpec? = nil,
        small: ChronoLiveActivitySurfaceSpec? = nil
    ) {
        self.activityURL = activityURL
        self.keyColor = keyColor
        self.banner = banner
        self.expanded = expanded
        self.compactLeading = compactLeading
        self.compactTrailing = compactTrailing
        self.minimal = minimal
        self.small = small
    }

    private enum CodingKeys: String, CodingKey {
        case activityURL, keyColor
        case banner, lockScreen
        case expanded, compactLeading, compactTrailing, minimal
        case small, supplementalSmall
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        activityURL = try? c.decodeIfPresent(String.self, forKey: .activityURL)
        keyColor = try? c.decodeIfPresent(ChronoColor.self, forKey: .keyColor)
        banner = (try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .banner))
            ?? (try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .lockScreen))
        expanded = try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .expanded)
        compactLeading = try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .compactLeading)
        compactTrailing = try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .compactTrailing)
        minimal = try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .minimal)
        small = (try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .small))
            ?? (try? c.decodeIfPresent(ChronoLiveActivitySurfaceSpec.self, forKey: .supplementalSmall))
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(activityURL, forKey: .activityURL)
        try c.encodeIfPresent(keyColor, forKey: .keyColor)
        try c.encodeIfPresent(banner, forKey: .banner)
        try c.encodeIfPresent(expanded, forKey: .expanded)
        try c.encodeIfPresent(compactLeading, forKey: .compactLeading)
        try c.encodeIfPresent(compactTrailing, forKey: .compactTrailing)
        try c.encodeIfPresent(minimal, forKey: .minimal)
        try c.encodeIfPresent(small, forKey: .small)
    }

    public func spec(for surface: ChronoLiveActivitySurface) -> ChronoLiveActivitySurfaceSpec? {
        switch surface {
        case .lockScreenBanner: return banner
        case .supplementalSmall: return small
        case .dynamicIslandExpanded: return expanded
        case .dynamicIslandCompactLeading: return compactLeading
        case .dynamicIslandCompactTrailing: return compactTrailing
        case .dynamicIslandMinimal: return minimal
        }
    }
}

// MARK: - ChronoTimelineEntry & ChronoDocument

/// A single timeline frame within a `ChronoDocument`, optionally providing size-specialized `smallNodes` and `largeNodes`.
public struct ChronoTimelineEntry: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var offsetSeconds: Int
    public var entryURL: String?
    public var nodes: [ChronoNode]
    public var smallNodes: [ChronoNode]?
    public var largeNodes: [ChronoNode]?

    public init(
        id: String = "main",
        offsetSeconds: Int = 0,
        entryURL: String? = nil,
        nodes: [ChronoNode],
        smallNodes: [ChronoNode]? = nil,
        largeNodes: [ChronoNode]? = nil
    ) {
        self.id = id
        self.offsetSeconds = offsetSeconds
        self.entryURL = entryURL
        self.nodes = nodes
        self.smallNodes = smallNodes
        self.largeNodes = largeNodes
    }

    private enum CodingKeys: String, CodingKey {
        case id, offsetSeconds, entryURL, nodes, smallNodes, largeNodes
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? "main"
        offsetSeconds = (try? c.decodeIfPresent(Int.self, forKey: .offsetSeconds)) ?? 0
        entryURL = try? c.decodeIfPresent(String.self, forKey: .entryURL)
        nodes = (try? c.decode([ChronoNode].self, forKey: .nodes)) ?? []
        smallNodes = try? c.decodeIfPresent([ChronoNode].self, forKey: .smallNodes)
        largeNodes = try? c.decodeIfPresent([ChronoNode].self, forKey: .largeNodes)
    }

    public func resolvedNodes(
        for targetSize: CGSize,
        defaultDesignSize: CGSize,
        variables: [String: Int],
        widgetID: String
    ) -> [ChronoNode] {
        let sourceNodes: [ChronoNode]
        let basisSize: CGSize
        if targetSize.width < 230, let smallNodes, !smallNodes.isEmpty {
            sourceNodes = smallNodes
            basisSize = CGSize(width: 158, height: 158)
        } else if targetSize.height > 230, let largeNodes, !largeNodes.isEmpty {
            sourceNodes = largeNodes
            basisSize = CGSize(width: 338, height: 354)
        } else {
            sourceNodes = nodes
            basisSize = defaultDesignSize
        }
        let sx = Double(targetSize.width / max(1, basisSize.width))
        let sy = Double(targetSize.height / max(1, basisSize.height))
        return sourceNodes.map {
            $0.resolvingVariables(variables, widgetID: widgetID).scaled(sx: sx, sy: sy)
        }
    }
}

/// Complete declarative widget document that can be serialized as JSON, constructed via Swift `@resultBuilder` DSL,
/// previewed live in SwiftUI, and compiled directly into a `.chrono-timeline` (`0xD1561A71`) archive.
public struct ChronoDocument: Codable, Sendable, Equatable, Identifiable {
    public var schemaVersion: Int
    public var id: String
    public var title: String
    public var subtitle: String
    public var defaultURL: String
    public var reloadIntervalSeconds: Int
    public var designWidth: Double
    public var designHeight: Double
    public var background: ChronoGradient?
    public var variables: [String: Int]
    public var entries: [ChronoTimelineEntry]
    public var liveActivity: ChronoLiveActivitySpec?

    public init(
        schemaVersion: Int = 1,
        id: String = UUID().uuidString.lowercased(),
        title: String,
        subtitle: String = "",
        defaultURL: String = "chronoarchive://open",
        reloadIntervalSeconds: Int = 900,
        designWidth: Double = 338,
        designHeight: Double = 158,
        background: ChronoGradient? = nil,
        variables: [String: Int] = [:],
        entries: [ChronoTimelineEntry],
        liveActivity: ChronoLiveActivitySpec? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.defaultURL = defaultURL
        self.reloadIntervalSeconds = reloadIntervalSeconds
        self.designWidth = designWidth
        self.designHeight = designHeight
        self.background = background
        self.variables = variables
        self.entries = entries
        self.liveActivity = liveActivity
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, id, title, subtitle, defaultURL, reloadIntervalSeconds
        case designWidth, designHeight, background, variables, entries, liveActivity
        case nodes, smallNodes, largeNodes
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = (try? c.decodeIfPresent(Int.self, forKey: .schemaVersion)) ?? 1
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString.lowercased()
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? "Dynamic Widget"
        subtitle = (try? c.decodeIfPresent(String.self, forKey: .subtitle)) ?? ""
        defaultURL = (try? c.decodeIfPresent(String.self, forKey: .defaultURL)) ?? "chronoarchive://open?widgetId=\(id)"
        reloadIntervalSeconds = (try? c.decodeIfPresent(Int.self, forKey: .reloadIntervalSeconds)) ?? 900
        designWidth = (try? c.decodeIfPresent(Double.self, forKey: .designWidth)) ?? 338
        designHeight = (try? c.decodeIfPresent(Double.self, forKey: .designHeight)) ?? 158
        background = try? c.decodeIfPresent(ChronoGradient.self, forKey: .background)
        variables = (try? c.decodeIfPresent([String: Int].self, forKey: .variables)) ?? [:]
        liveActivity = try? c.decodeIfPresent(ChronoLiveActivitySpec.self, forKey: .liveActivity)

        if let decodedEntries = try? c.decode([ChronoTimelineEntry].self, forKey: .entries), !decodedEntries.isEmpty {
            entries = decodedEntries
        } else {
            let directNodes = (try? c.decode([ChronoNode].self, forKey: .nodes)) ?? []
            let directSmall = try? c.decodeIfPresent([ChronoNode].self, forKey: .smallNodes)
            let directLarge = try? c.decodeIfPresent([ChronoNode].self, forKey: .largeNodes)
            entries = [
                ChronoTimelineEntry(
                    id: "main",
                    offsetSeconds: 0,
                    nodes: directNodes,
                    smallNodes: directSmall,
                    largeNodes: directLarge
                ),
            ]
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(subtitle, forKey: .subtitle)
        try c.encode(defaultURL, forKey: .defaultURL)
        try c.encode(reloadIntervalSeconds, forKey: .reloadIntervalSeconds)
        try c.encode(designWidth, forKey: .designWidth)
        try c.encode(designHeight, forKey: .designHeight)
        try c.encodeIfPresent(background, forKey: .background)
        try c.encode(variables, forKey: .variables)
        try c.encode(entries, forKey: .entries)
        try c.encodeIfPresent(liveActivity, forKey: .liveActivity)
    }

    public var defaultDesignSize: CGSize {
        CGSize(width: designWidth, height: designHeight)
    }

    /// Preferred point dimensions for `surface`, honoring any custom `width`/`height` configured in `liveActivity`.
    public func preferredPointSize(for surface: ChronoLiveActivitySurface) -> CGSize {
        let fallback = surface.defaultPointSize
        guard let spec = liveActivity?.spec(for: surface) else {
            return fallback
        }
        return CGSize(
            width: spec.width ?? Double(fallback.width),
            height: spec.height ?? Double(fallback.height)
        )
    }

    /// Resolves variable-interpolated, size-adapted `ChronoNode` layers and background for `surface`.
    /// When `liveActivity` omits a surface, a balanced fallback layout is derived from the primary widget entry.
    public func resolvedLiveActivitySurface(
        _ surface: ChronoLiveActivitySurface,
        targetSize: CGSize? = nil
    ) -> (size: CGSize, background: ChronoGradient?, nodes: [ChronoNode]) {
        let designSize = preferredPointSize(for: surface)
        let actualSize = targetSize ?? designSize

        if let spec = liveActivity?.spec(for: surface) {
            let sx = Double(actualSize.width / max(1, designSize.width))
            let sy = Double(actualSize.height / max(1, designSize.height))
            let resolvedNodes = spec.nodes.map {
                $0.resolvingVariables(variables, widgetID: id).scaled(sx: sx, sy: sy)
            }
            let bg = surface.isDynamicIsland ? spec.background : (spec.background ?? background)
            return (actualSize, bg, resolvedNodes)
        }

        let accent = liveActivity?.keyColor ?? ChronoColor("#38BDF8")
        let entry = entries.first ?? ChronoTimelineEntry(nodes: [])

        switch surface {
        case .lockScreenBanner, .supplementalSmall:
            let nodes = entry.resolvedNodes(
                for: actualSize,
                defaultDesignSize: defaultDesignSize,
                variables: variables,
                widgetID: id
            )
            return (actualSize, background, nodes)

        case .dynamicIslandExpanded:
            // Keep top TrueDepth camera pill zone (x: 120...254, y: 0...44) clear and scale widget body below y=44.
            let bodyHeight = max(60.0, Double(actualSize.height) - 44.0)
            let sx = Double(actualSize.width / max(1, defaultDesignSize.width))
            let sy = bodyHeight / max(1.0, Double(defaultDesignSize.height))
            let shiftedBody = entry.nodes.map {
                $0.resolvingVariables(variables, widgetID: id)
                    .scaled(sx: sx, sy: sy)
                    .translated(dx: 0, dy: 44)
            }
            var header: [ChronoNode] = [
                .text(.init(
                    text: title,
                    x: 18, y: 16, fontSize: 12, weight: .bold, color: accent, maxWidth: 102
                )),
            ]
            if let firstKey = variables.keys.sorted().first, let val = variables[firstKey] {
                header.append(.text(.init(
                    text: "\(val)",
                    x: Double(actualSize.width) - 88, y: 15, fontSize: 13, weight: .bold,
                    align: .right, color: "#FFFFFF", maxWidth: 70
                )))
            }
            return (actualSize, nil, header + shiftedBody)

        case .dynamicIslandCompactLeading:
            let shortTitle = String(title.prefix(7))
            let nodes: [ChronoNode] = [
                .circle(.init(cx: 13, cy: Double(actualSize.height) * 0.5, radius: 5, fill: accent)),
                .text(.init(
                    text: shortTitle,
                    x: 22, y: (Double(actualSize.height) - 13) * 0.5,
                    fontSize: 11.5, weight: .bold, color: "#FFFFFF", maxWidth: Double(actualSize.width) - 24
                )),
            ]
            return (actualSize, nil, nodes)

        case .dynamicIslandCompactTrailing:
            let trailingLabel: String = {
                if let firstKey = variables.keys.sorted().first, let val = variables[firstKey] {
                    return "\(val)"
                }
                return "LIVE"
            }()
            let nodes: [ChronoNode] = [
                .text(.init(
                    text: trailingLabel,
                    x: 4, y: (Double(actualSize.height) - 14) * 0.5,
                    fontSize: 12.5, weight: .bold, design: .rounded, align: .right,
                    color: accent, maxWidth: Double(actualSize.width) - 12
                )),
            ]
            return (actualSize, nil, nodes)

        case .dynamicIslandMinimal:
            let cx = Double(actualSize.width) * 0.5
            let cy = Double(actualSize.height) * 0.5
            let nodes: [ChronoNode] = [
                .circle(.init(cx: cx, cy: cy, radius: 11, stroke: accent, lineWidth: 2.2)),
                .circle(.init(cx: cx, cy: cy, radius: 4.5, fill: accent)),
            ]
            return (actualSize, nil, nodes)
        }
    }
}
