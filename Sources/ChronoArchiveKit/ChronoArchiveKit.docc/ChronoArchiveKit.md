# ``ChronoArchiveKit``

Build, inspect, preview, and compile `.chrono-timeline` (`0xD1561A71`) widget archives with dynamic JSON schemas, declarative Swift DSL, and CoreAnimation-backed `DisplayList` operators.

## Overview

`ChronoArchiveKit` layers ergonomic declarative authoring and `@3x` Retina previewing on top of `ChronoArchiveCore`'s binary `.chrono-timeline` container and `DisplayList` Protobuf builders:

- Use ``ChronoDocument``, ``ChronoTimelineEntry``, and ``ChronoNode`` to represent dynamic widget layouts as `Codable` JSON or `@ChronoNodeBuilder` Swift trees.
- Use ``ChronoArchiveCompiler`` to compile documents into `0xD1561A71` `.chrono-timeline` archives.
- Use ``ChronoPreviewView`` to preview animated and interactive widgets live inside any SwiftUI app across iOS, macOS, and visionOS.
- Use ``ChronoFXPresets`` to explore ready-made 60fps effect animations, `CAFilter` liquid Metaballs, live `CABackdropLayer` materials, `VariableBlurStyle` masks, and 3D perspective transforms.

## Topics

### Documents & Swift DSL

- ``ChronoDocument``
- ``ChronoTimelineEntry``
- ``ChronoNode``
- ``ChronoColor``
- ``ChronoGradient``
- ``ChronoNodeBuilder``
- ``ChronoTimelineBuilder``

### Compilation & Live Preview

- ``ChronoArchiveCompiler``
- ``ChronoVectorRenderer``
- ``ChronoPreviewView``
- ``ChronoFXPresets``
