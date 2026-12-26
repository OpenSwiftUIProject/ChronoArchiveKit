# ``ChronoArchiveKit``

Build, inspect, preview, and compile `.chrono-timeline` widget archives and `.activity-archive` Live Activity archives (`0xD1561A71`) with dynamic JSON schemas, declarative Swift DSL, and CoreAnimation-backed `DisplayList` operators.

## Overview

`ChronoArchiveKit` layers ergonomic declarative authoring and `@3x` Retina previewing on top of `ChronoArchiveCore`'s binary `0xD1561A71` container and `DisplayList` Protobuf builders:

- Use ``ChronoDocument``, ``ChronoTimelineEntry``, ``ChronoLiveActivitySpec``, and ``ChronoNode`` to represent dynamic widget and Live Activity layouts as `Codable` JSON or `@ChronoNodeBuilder` Swift trees.
- Use ``ChronoArchiveCompiler`` to compile documents into `0xD1561A71` `.chrono-timeline` and multi-surface `.activity-archive` payloads.
- Use ``ChronoPreviewView`` and ``ChronoDynamicIslandCompactPreviewView`` to preview animated and interactive widgets, Lock Screen banners, and Dynamic Island surfaces live inside any SwiftUI app across iOS, macOS, and visionOS.
- Use ``ChronoVariableAction`` to build widget tap links and apply them to a document.

The separate `ChronoArchiveSamples` product contains a sample document for each archive effect.

## Topics

### Documents & Swift DSL

- ``ChronoDocument``
- ``ChronoTimelineEntry``
- ``ChronoLiveActivitySpec``
- ``ChronoLiveActivitySurfaceSpec``
- ``ChronoNode``
- ``ChronoColor``
- ``ChronoGradient``
- ``ChronoNodeBuilder``
- ``ChronoTimelineBuilder``
- ``ChronoVariableAction``

### Compilation & Live Preview

- ``ChronoArchiveCompiler``
- ``ChronoVectorRenderer``
- ``ChronoPreviewView``
- ``ChronoDynamicIslandCompactPreviewView``
