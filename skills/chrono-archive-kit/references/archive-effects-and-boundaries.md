# Archive-Level 60/120fps Effects, Low-Level Builder & Platform Boundaries

Use this reference when authoring continuous CoreAnimation widget animations, real-time `CAFilter` optical effects, or custom low-level `DisplayList` Protobuf archives.

## 1. Four Signature Archive-Level Effect Recipes

All four patterns run natively inside SpringBoard's archive host (and `OpenSwiftUI`'s `_ArchivedViewStates` renderer) at 60/120fps with **zero timeline reloads**. Built-in reference implementations live in `ChronoFXPresets`.

### 1.1 Continuous 360° Spin + Breathing Aura (`Effect` Tag `11`)
- **Spinning rotor**: Set `easeInOut: false, autoreverses: false, repeatForever: true` on `rotationAnimation` (`0° → 360°`).
- **Breathing halo**: Nest or layer an `effectGroup` with `scaleAnimation` (`0.86 → 1.14`, `easeInOut: true, autoreverses: true, repeatForever: true`) and `opacityAnimation` (`0.35 → 0.95`).

```swift
ChronoNode.effectGroup(
    x: 217, y: 27, width: 104, height: 104,
    rotationAnimation: .init(
        fromDegrees: 0, toDegrees: 360,
        duration: 4.2, easeInOut: false, autoreverses: false, repeatForever: true
    )
) {
    ChronoNode.circle(.init(cx: 52, cy: 52, radius: 47, fill: "#090D16", stroke: "#334155", lineWidth: 1.5))
    ChronoNode.roundedRect(.init(x: 49, y: 7, width: 6, height: 14, cornerRadius: 3, fill: "#38BDF8"))
}
```

### 1.2 Real-Time Liquid Metaball Fusion (`CompositingGroup` + `blur` + `alphaThreshold`)
Standard SwiftUI only exposes `alphaThreshold` inside static-rasterized `Canvas` views, which cannot animate continuously inside a widget archive. At the `DisplayList` level, combining `compositingGroup: true` + `alphaThreshold` on an outer `effectGroup` with `blurRadius` + `offsetAnimation` / `scaleAnimation` on inner child `effectGroup`s creates live GPU liquid droplet fusion and snapping:

```swift
ChronoNode.effectGroup(
    x: 182, y: 12, width: 146, height: 134,
    compositingGroup: true,
    alphaThreshold: .init(threshold: 0.42, color: "#38BDF8")
) {
    // Anchor droplet (blurred alpha field)
    ChronoNode.effectGroup(
        x: 0, y: 0, width: 146, height: 134,
        blurRadius: 12,
        scaleAnimation: .init(fromScale: 0.92, toScale: 1.08, duration: 2.2)
    ) {
        ChronoNode.circle(.init(cx: 73, cy: 67, radius: 28, fill: "#38BDF8"))
    }
    // Orbiting satellite droplet merging & separating smoothly
    ChronoNode.effectGroup(
        x: 0, y: 0, width: 146, height: 134,
        blurRadius: 12,
        offsetAnimation: .init(fromX: -34, fromY: -18, toX: 34, toY: 18, duration: 2.6)
    ) {
        ChronoNode.circle(.init(cx: 73, cy: 67, radius: 20, fill: "#38BDF8"))
    }
}
```

### 1.3 Live `CABackdropLayer` Frosted Glass + Progressive `VariableBlurStyle`
1. Emit colourful moving orbs first (`effectGroup` with `offsetAnimation`).
2. Emit `ChronoNode.backdropGlass(...)` (`DisplayList.Content.Value.backdrop`, Tag `11`) over the region—SpringBoard instantiates a real `CABackdropLayer` refracting the moving orbs behind it.
3. Optionally wrap background imagery in an `effectGroup` with `variableBlur: .init(radius: 14, direction: .bottomToTop)` (`DisplayList.Filter` Tag `18` with a generated gradient alpha mask attachment).
4. Place crisp typography and `ChronoNode.linkButton` controls **after** `backdropGlass`.

### 1.4 3D Perspective Floating Card (`_Rotation3DEffect` `m34`)
Combine `rotation3D` (`DisplayList.Effect` Tag `22` carrying full 4×4 `CATransform3D` with `m34 = -1 / distance` foreshortening) with a gentle `offsetAnimation` or `scaleAnimation` float:

```swift
ChronoNode.effectGroup(
    x: 184, y: 20, width: 138, height: 118,
    rotation3D: .init(angleDegrees: -18, axisX: 0.22, axisY: 1.0, axisZ: 0.04, perspective: 0.85),
    offsetAnimation: .init(fromX: 0, fromY: -4, toX: 0, toY: 5, duration: 2.4)
) {
    ChronoNode.roundedRect(.init(
        x: 4, y: 8, width: 130, height: 102, cornerRadius: 18,
        gradient: ChronoGradient(colors: ["#6366F1", "#EC4899", "#F59E0B"])
    ))
    ChronoNode.text(.init(text: "VIP PASS", x: 18, y: 24, fontSize: 13, weight: .heavy, color: "#FFFFFF"))
}
```

---

## 2. Low-Level `DisplayListArchiveBuilder` (`ChronoArchiveCore`)

When you need fine-grained control over raw `0xD1561A71` attachments without `ChronoDocument`, link `ChronoArchiveCore` directly:

- **Container I/O**:
  - `ChronoArchiveWriter`: Appends 16-byte aligned attachments with automatic SHA-256 deduplication (`addAttachment(_:deduplicate:)`), returning attachment indices referenced by `DisplayList` Protobuf items and the trailing JSON `ChronoArchiveMetadata` directory.
  - `ChronoArchiveReader`: Zero-copy parser for `0xD1561A71` headers, metadata JSON, `NSKeyedArchiver` auxiliary plists, and state Protobuf slices.
- **Primitive & Effect Builders (`DisplayListArchiveBuilder`)**:
  - Content items: `encodeColorFillItem`, `encodeImageItem`, `encodeBackdropItem`, `encodeShapeItem`
  - Filters & groups: `encodeCompositingGroupItem`, `encodeBlurFilterItem`, `encodeAlphaThresholdFilterItem`, `encodeVariableBlurFilterItem`, `encodeRoundedRectClipMaskItem`
  - Transforms & animations: `encodeOffsetAnimationItem`, `encodeScaleAnimationItem`, `encodeRotationAnimationItem`, `encodeOpacityAnimationItem`, `encodeTransform3DItem`
  - Interactive modifiers: `encodeArchivableModifierItem(factoryID:bplistAttachmentIndex:childItems:frame:identity:)` (`"SwiftUI.ArchivableLinkModifier"` or `"WidgetKit.WidgetURLModifier"`)

---

## 3. Verified Platform Boundaries (iOS 17 / iOS 18.5 / macOS 15+)

| Feature | Status | Guidance |
| :--- | :--- | :--- |
| `Effect` Tag `11` (`Offset`, `Scale`, `Rotation`, `Opacity` + `RepeatAnimation`) | Supported | Runs directly on `CALayer` render server (`CAAnimation`), 0% extension CPU after archival. |
| `CAFilter` (`blur`, `alphaThreshold`, `VariableBlurStyle`) | Supported | Evaluated on GPU by CoreAnimation / WindowServer. |
| `Content` Tag `11` (`BackdropEffect` / `CABackdropLayer`) | Supported | Refracts layers behind the backdrop node within the widget's hosting tree. |
| `Effect` Tag `12` (`SwiftUI.ArchivableLinkModifier`) | Supported | Ensure `containsInteractiveControls = true` in `viewMetadata` (handled automatically by `ChronoArchiveCompiler`). |
| `Effect` Tag `9/17` (`RBShader` custom Metal shader) | **Blocked by OS** | iOS 18.5 rejects archived Metal shader deserialization (`RBCodableError Code=-1`). Do not emit `RBShader` tags in `.chrono-timeline` archives. |
