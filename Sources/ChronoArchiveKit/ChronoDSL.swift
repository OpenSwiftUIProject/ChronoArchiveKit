import CoreGraphics
import Foundation

// MARK: - Result Builders

@resultBuilder
public enum ChronoNodeBuilder {
    public static func buildBlock(_ components: [ChronoNode]...) -> [ChronoNode] {
        components.flatMap { $0 }
    }

    public static func buildExpression(_ expression: ChronoNode) -> [ChronoNode] {
        [expression]
    }

    public static func buildExpression(_ expression: [ChronoNode]) -> [ChronoNode] {
        expression
    }

    public static func buildOptional(_ component: [ChronoNode]?) -> [ChronoNode] {
        component ?? []
    }

    public static func buildEither(first component: [ChronoNode]) -> [ChronoNode] {
        component
    }

    public static func buildEither(second component: [ChronoNode]) -> [ChronoNode] {
        component
    }

    public static func buildArray(_ components: [[ChronoNode]]) -> [ChronoNode] {
        components.flatMap { $0 }
    }
}

@resultBuilder
public enum ChronoTimelineBuilder {
    public static func buildBlock(_ components: [ChronoTimelineEntry]...) -> [ChronoTimelineEntry] {
        components.flatMap { $0 }
    }

    public static func buildExpression(_ expression: ChronoTimelineEntry) -> [ChronoTimelineEntry] {
        [expression]
    }

    public static func buildOptional(_ component: [ChronoTimelineEntry]?) -> [ChronoTimelineEntry] {
        component ?? []
    }

    public static func buildEither(first component: [ChronoTimelineEntry]) -> [ChronoTimelineEntry] {
        component
    }

    public static func buildEither(second component: [ChronoTimelineEntry]) -> [ChronoTimelineEntry] {
        component
    }

    public static func buildArray(_ components: [[ChronoTimelineEntry]]) -> [ChronoTimelineEntry] {
        components.flatMap { $0 }
    }
}

// MARK: - Declarative Swift DSL Extensions

extension ChronoDocument {
    /// Creates a `ChronoDocument` with a single timeline entry built using `@ChronoNodeBuilder`.
    public init(
        id: String = UUID().uuidString.lowercased(),
        title: String,
        subtitle: String = "",
        defaultURL: String = "chronoarchive://open",
        reloadIntervalSeconds: Int = 900,
        designWidth: Double = 338,
        designHeight: Double = 158,
        background: ChronoGradient? = nil,
        variables: [String: Int] = [:],
        liveActivity: ChronoLiveActivitySpec? = nil,
        @ChronoNodeBuilder content: () -> [ChronoNode]
    ) {
        self.init(
            id: id,
            title: title,
            subtitle: subtitle,
            defaultURL: defaultURL,
            reloadIntervalSeconds: reloadIntervalSeconds,
            designWidth: designWidth,
            designHeight: designHeight,
            background: background,
            variables: variables,
            entries: [ChronoTimelineEntry(nodes: content())],
            liveActivity: liveActivity
        )
    }

    /// Creates a multi-entry `ChronoDocument` built using `@ChronoTimelineBuilder`.
    public init(
        id: String = UUID().uuidString.lowercased(),
        title: String,
        subtitle: String = "",
        defaultURL: String = "chronoarchive://open",
        reloadIntervalSeconds: Int = 900,
        designWidth: Double = 338,
        designHeight: Double = 158,
        background: ChronoGradient? = nil,
        variables: [String: Int] = [:],
        liveActivity: ChronoLiveActivitySpec? = nil,
        @ChronoTimelineBuilder entries: () -> [ChronoTimelineEntry]
    ) {
        self.init(
            id: id,
            title: title,
            subtitle: subtitle,
            defaultURL: defaultURL,
            reloadIntervalSeconds: reloadIntervalSeconds,
            designWidth: designWidth,
            designHeight: designHeight,
            background: background,
            variables: variables,
            entries: entries(),
            liveActivity: liveActivity
        )
    }
}

extension ChronoLiveActivitySurfaceSpec {
    public init(
        width: Double? = nil,
        height: Double? = nil,
        background: ChronoGradient? = nil,
        @ChronoNodeBuilder content: () -> [ChronoNode]
    ) {
        self.init(
            width: width,
            height: height,
            background: background,
            nodes: content()
        )
    }
}

extension ChronoTimelineEntry {
    public init(
        id: String = "main",
        offsetSeconds: Int = 0,
        entryURL: String? = nil,
        @ChronoNodeBuilder nodes: () -> [ChronoNode]
    ) {
        self.init(id: id, offsetSeconds: offsetSeconds, entryURL: entryURL, nodes: nodes())
    }

    public init(
        id: String = "main",
        offsetSeconds: Int = 0,
        entryURL: String? = nil,
        @ChronoNodeBuilder medium: () -> [ChronoNode],
        @ChronoNodeBuilder small: () -> [ChronoNode]
    ) {
        self.init(
            id: id,
            offsetSeconds: offsetSeconds,
            entryURL: entryURL,
            nodes: medium(),
            smallNodes: small()
        )
    }
}

// MARK: - Ergonomic Node Constructors & Fluent Effect Chaining

extension ChronoNode {
    public static func effectGroup(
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
        @ChronoNodeBuilder children: () -> [ChronoNode]
    ) -> ChronoNode {
        .effectGroup(EffectGroupNode(
            x: x,
            y: y,
            width: width,
            height: height,
            clipCornerRadius: clipCornerRadius,
            compositingGroup: compositingGroup,
            blurRadius: blurRadius,
            blurIsOpaque: blurIsOpaque,
            blurDither: blurDither,
            variableBlur: variableBlur,
            alphaThreshold: alphaThreshold,
            rotation3D: rotation3D,
            offsetAnimation: offsetAnimation,
            scaleAnimation: scaleAnimation,
            rotationAnimation: rotationAnimation,
            opacityAnimation: opacityAnimation,
            children: children()
        ))
    }
}

// MARK: - Animation Shorthands

extension ChronoNode.RotationAnimSpec {
    /// A constant-speed clockwise rotation that never stops.
    public static func spin(period: Double) -> Self {
        Self(fromDegrees: 0, toDegrees: 360, duration: period, easeInOut: false, autoreverses: false)
    }
}

extension ChronoNode.OffsetAnimSpec {
    /// Drifts back and forth between two offsets.
    public static func drift(from: CGPoint, to: CGPoint, duration: Double) -> Self {
        Self(fromX: from.x, fromY: from.y, toX: to.x, toY: to.y, duration: duration)
    }

    /// Travels from the resting position to `offset`, then restarts.
    public static func sweep(to offset: CGPoint, duration: Double) -> Self {
        Self(toX: offset.x, toY: offset.y, duration: duration, autoreverses: false)
    }
}
