# `ChronoDocument` JSON Schema, Node Reference & LLM Prompting

Use this reference when generating, validating, or debugging `ChronoDocument` JSON payloads (for server-driven widgets or LLM structured output) or `@ChronoNodeBuilder` trees.

## Table of Contents
1. [Top-Level `ChronoDocument` & `ChronoTimelineEntry`](#1-top-level-chronodocument--chronotimelineentry)
2. [Adaptive Colors, Gradients, Fonts & Vector Icons](#2-adaptive-colors-gradients-fonts--vector-icons)
3. [All 11 `ChronoNode` Types & Fields](#3-all-11-chrononode-types--fields)
4. [Variable Interpolation & State Bindings](#4-variable-interpolation--state-bindings)
5. [Ready-to-Use System Prompt for LLM Widget Generation](#5-ready-to-use-system-prompt-for-llm-widget-generation)

---

## 1. Top-Level `ChronoDocument` & `ChronoTimelineEntry`

```json
{
  "schemaVersion": 2,
  "id": "focus-sprint",
  "title": "Focus Sprint",
  "subtitle": "Live timer & quick actions",
  "defaultURL": "myapp://widget/{{id}}",
  "reloadIntervalSeconds": 900,
  "designWidth": 338,
  "designHeight": 158,
  "background": {
    "colors": [
      { "light": "#F8FAFC", "dark": "#090D16" },
      { "light": "#EEF2FF", "dark": "#1E1B4B" }
    ],
    "startX": 0.0,
    "startY": 0.0,
    "endX": 1.0,
    "endY": 1.0
  },
  "variables": {
    "pomodoros": 3,
    "goal": 5
  },
  "entries": [
    {
      "id": "main",
      "offsetSeconds": 0,
      "entryURL": "myapp://open?id={{id}}",
      "nodes": [],
      "smallNodes": null,
      "largeNodes": null
    }
  ],
  "liveActivity": {
    "keyColor": "#10B981",
    "activityURL": "myapp://activity/{{id}}",
    "banner": { "width": 374, "height": 144, "background": null, "nodes": [] },
    "small": null,
    "expanded": { "width": 374, "height": 148, "nodes": [] },
    "compactLeading": { "width": 64, "height": 36.67, "nodes": [] },
    "compactTrailing": { "width": 56, "height": 36.67, "nodes": [] },
    "minimal": { "width": 36, "height": 36.67, "nodes": [] }
  }
}
```

- **Canvas dimensions**:
  - `nodes` (default medium canvas): `338 × 158` (`designWidth` × `designHeight`, keep safe content inside `14...324` X and `12...146` Y).
  - `smallNodes` (optional `systemSmall` override): `158 × 158` basis.
  - `largeNodes` (optional `systemLarge` override): `338 × 354` basis.
  - `liveActivity` (optional `ChronoLiveActivitySpec` for `.activity-archive` Lock Screen & Dynamic Island surfaces; omit to auto-derive from `entries[0]`):
    - `banner` (JSON alias `lockScreen`): `374 × 144` basis (`height` customizable, e.g. `136...160`).
    - `small` (JSON alias `supplementalSmall`, Watch / StandBy Smart Stack): `158 × 74` basis.
    - `expanded` (Dynamic Island Expanded): `374 × 148` basis — keep `x: 124...250, y: 0...40` clear of the top-center TrueDepth camera cutout!
    - `compactLeading`: `64 × 36.67` basis; `compactTrailing`: `56 × 36.67` basis; `minimal`: `36 × 36.67` basis (Dynamic Island always renders on a pure black dark-mode capsule).
- **Resilient decoding**: Top-level `"nodes": [...]` without `"entries"` is also accepted by `ChronoDocument.init(from:)` and automatically wrapped into a single `main` entry.

---

## 2. Adaptive Colors, Gradients, Fonts & Vector Icons

- **`ChronoColor`**: Accepts either a plain hex string (`"#38BDF8"`, `"#FFFFFF30"` with alpha) or a light/dark object (`{"light": "#0F172A", "dark": "#F8FAFC"}`).
- **`ChronoGradient`**: Accepts `{"colors": [<ChronoColor>, ...], "startX": 0, "startY": 0, "endX": 1, "endY": 1}`, `{"light": "#...", "dark": "#..."}`, or a single hex string `"#0F172A"`.
- **`ChronoFontWeight`**: `"light"`, `"regular"`, `"medium"`, `"semibold"`, `"bold"`, `"heavy"`.
- **`ChronoFontDesign`**: `"default"`, `"rounded"`, `"monospaced"`, `"serif"`.
- **`ChronoTextAlign`**: `"left"`, `"center"`, `"right"`.
- **`ChronoVectorIcon`** (20 built-in crisp vector glyphs, zero external image assets required):
  `sparkles`, `bolt`, `check`, `plus`, `heart`, `star`, `flame`, `clock`, `calendar`, `bell`, `mail`, `trophy`, `moon`, `refresh`, `play`, `cart`, `server`, `plane`, `qrcode`, `map`.

---

## 3. All 11 `ChronoNode` Types & Fields

Every node object carries `"type"`. Coordinate origin `(0, 0)` is the **top-left corner** of the canvas (or the top-left corner of the enclosing `effectGroup`).

### 3.1 `roundedRect` (aliases: `rect`, `box`, `card`)
```json
{
  "type": "roundedRect",
  "x": 16, "y": 16, "width": 140, "height": 64,
  "cornerRadius": 14,
  "fill": { "light": "#FFFFFF", "dark": "#1E293B" },
  "gradient": null,
  "stroke": "#33415566",
  "lineWidth": 1.0
}
```

### 3.2 `circle` (alias: `dot`)
Note: Positioned by center `(cx, cy)` and `radius`.
```json
{
  "type": "circle",
  "cx": 52, "cy": 52, "radius": 24,
  "fill": "#38BDF8",
  "stroke": "#BAE6FD",
  "lineWidth": 1.5
}
```

### 3.3 `text` (alias: `label`)
Note: `(x, y)` is the top-left of the text layout box (`maxWidth` defaults to remaining canvas width).
```json
{
  "type": "text",
  "text": "Session #{{pomodoros}}",
  "x": 16, "y": 44,
  "fontSize": 20,
  "weight": "bold",
  "design": "rounded",
  "align": "left",
  "color": { "light": "#0F172A", "dark": "#F8FAFC" },
  "maxWidth": 190,
  "maxLines": 2,
  "lineSpacing": 2
}
```

### 3.4 `badge` (aliases: `pill`, `tag`)
Auto-sized capsule pill with optional leading `ChronoVectorIcon`.
```json
{
  "type": "badge",
  "text": "LIVE 60FPS",
  "icon": "sparkles",
  "x": 16, "y": 14,
  "height": 22,
  "fontSize": 10.5,
  "background": "#38BDF826",
  "foreground": "#38BDF8"
}
```

### 3.5 `progressBar` (alias: `progress`)
`progress` is `0.0...1.0` (or dynamically computed from `variables[stateKey] / maxValue`).
```json
{
  "type": "progressBar",
  "x": 16, "y": 96, "width": 170, "height": 8,
  "progress": 0.6,
  "stateKey": "pomodoros",
  "maxValue": 5,
  "trackColor": "#334155",
  "fillColor": "#10B981"
}
```

### 3.6 `ringGauge` (alias: `ring`)
Circular progress gauge centered at `(cx, cy)` with optional centered `valueText` and `labelText`.
```json
{
  "type": "ringGauge",
  "cx": 274, "cy": 79, "radius": 44, "lineWidth": 8,
  "progress": 0.6,
  "stateKey": "pomodoros",
  "maxValue": 5,
  "trackColor": "#1E293B",
  "strokeColor": "#818CF8",
  "valueText": "{{pomodoros}}/5",
  "labelText": "DONE",
  "textColor": "#F8FAFC"
}
```

### 3.7 `sparkline` (alias: `chart`)
Mini data chart (`"style": "bars"` or `"line"`).
```json
{
  "type": "sparkline",
  "x": 196, "y": 84, "width": 124, "height": 48,
  "values": [12, 19, 15, 28, 24, 34, 31],
  "style": "bars",
  "color": "#38BDF8"
}
```

### 3.8 `airmailStripe` (alias: `stripe`)
Decorative diagonal stripe banner (great for postcard/ticket headers).
```json
{
  "type": "airmailStripe",
  "x": 0, "y": 0, "width": 338, "height": 6,
  "primaryColor": "#DC2626",
  "secondaryColor": "#2563EB"
}
```

### 3.9 `linkButton` (aliases: `button`, `cta`)
Compiles to a coordinate-targeted `SwiftUI.ArchivableLinkModifier` hotspot (`DisplayList.Effect` Tag `12`) so multiple buttons in one widget trigger distinct URLs.
```json
{
  "type": "linkButton",
  "x": 16, "y": 114, "width": 126, "height": 30,
  "cornerRadius": 15,
  "label": "Complete +1",
  "icon": "check",
  "fontSize": 11.5,
  "background": "#10B981",
  "foreground": "#022C22",
  "borderColor": null,
  "url": "myapp://mutate?id={{id}}&key=pomodoros&delta=1",
  "pressScale": 0.94,
  "appIntent": "CompletePomodoroIntent"
}
```
- `pressScale` (optional): scale while the button is pressed. Values that are not positive, or equal to `1`, disable it.
- `appIntent` (optional): type name of an intent the widget seeds with `ChronoIntentSeedButton`. It runs without opening the app. When no seeded intent matches, the button opens `url` instead, so always provide one.

### 3.10 `backdropGlass` (alias: `backdrop`)
Compiles to a live `CABackdropLayer` (`DisplayList.Content` Tag `11`) refracting any static or animated layers placed earlier in `nodes`.
```json
{
  "type": "backdropGlass",
  "x": 14, "y": 14, "width": 196, "height": 130,
  "cornerRadius": 20,
  "blurRadius": 16,
  "blurIsOpaque": true,
  "blurDither": true,
  "saturation": 1.65,
  "tint": "#FFFFFF22",
  "borderColor": "#FFFFFF55"
}
```

### 3.11 `effectGroup` (aliases: `animatedGroup`, `filterGroup`)
Compiles to an isolated CoreAnimation / `CAFilter` subtree. **All child coordinates inside `children` are local to `(x, y)`** (`(0, 0)` is the top-left of the `effectGroup`).
```json
{
  "type": "effectGroup",
  "x": 217, "y": 27, "width": 104, "height": 104,
  "clipCornerRadius": null,
  "compositingGroup": true,
  "blurRadius": null,
  "blurIsOpaque": null,
  "blurDither": null,
  "variableBlur": null,
  "alphaThreshold": null,
  "rotation3D": null,
  "offsetAnimation": null,
  "scaleAnimation": null,
  "rotationAnimation": {
    "fromDegrees": 0,
    "toDegrees": 360,
    "anchorX": 0.5,
    "anchorY": 0.5,
    "duration": 4.5,
    "easeInOut": false,
    "autoreverses": false,
    "repeatForever": true,
    "delay": 0
  },
  "opacityAnimation": null,
  "children": [
    { "type": "circle", "cx": 52, "cy": 52, "radius": 46, "fill": "#090D16", "stroke": "#334155", "lineWidth": 1.5 },
    { "type": "roundedRect", "x": 49, "y": 8, "width": 6, "height": 14, "cornerRadius": 3, "fill": "#38BDF8" }
  ]
}
```

---

## 4. Variable Interpolation & State Bindings

- `variables` is a `[String: Int]` dictionary on `ChronoDocument` (e.g. `{"streak": 7, "cups": 4}`).
- Every `text`, `badge.text`, `ringGauge.valueText`, `ringGauge.labelText`, `linkButton.label`, `linkButton.url`, `defaultURL`, and `entryURL` automatically substitutes:
  - `{{id}}` → `document.id`
  - `{{<key>}}` → `String(variables[key])`
- `progressBar` and `ringGauge` accept `"stateKey": "<key>"` and `"maxValue": 10` to recompute `progress` automatically whenever `variables[key]` changes.

---

## 5. Ready-to-Use System Prompt for LLM Widget Generation

Copy or adapt this system instruction when building AI chat-to-widget apps with `ChronoArchiveKit`:

```text
Output ONLY valid JSON matching ChronoDocument (schemaVersion: 2, designWidth: 338, designHeight: 158).
Coordinate system: top-left (0,0), medium canvas 338x158 pt (keep content inside 14..324 x, 12..146 y).
Colors: hex "#RRGGBB" or "#RRGGBBAA", or {"light":"#...","dark":"#..."}.
Supported node "type" values in entries[0].nodes:
- "roundedRect": {x, y, width, height, cornerRadius, fill?, gradient?, stroke?, lineWidth?}
- "circle": {cx, cy, radius, fill?, stroke?, lineWidth?}
- "text": {text, x, y, fontSize, weight, design, align, color, maxWidth?, maxLines?}
- "badge": {text, icon?, x, y, height, fontSize, background, foreground}
- "progressBar": {x, y, width, height, progress, stateKey?, maxValue?, trackColor, fillColor}
- "ringGauge": {cx, cy, radius, lineWidth, progress, stateKey?, maxValue?, trackColor, strokeColor, valueText?, labelText?, textColor?}
- "sparkline": {x, y, width, height, values, style ("bars"|"line"), color}
- "linkButton": {x, y, width, height, cornerRadius, label, icon?, fontSize, background, foreground, url, pressScale?}
- "backdropGlass": {x, y, width, height, cornerRadius, blurRadius, blurIsOpaque, blurDither, saturation, tint, borderColor?}
- "effectGroup": {x, y, width, height, clipCornerRadius?, compositingGroup?, blurRadius?, blurIsOpaque?, blurDither?, variableBlur?: {radius, direction, isOpaque, dither}, alphaThreshold?: {threshold, color}, rotation3D?: {angleDegrees, axisX, axisY, axisZ, perspective}, offsetAnimation?: {fromX, fromY, toX, toY, duration, easeInOut, autoreverses, repeatForever, delay}, scaleAnimation?: {fromScale, toScale, anchorX, anchorY, duration, easeInOut, autoreverses, repeatForever, delay}, rotationAnimation?: {fromDegrees, toDegrees, anchorX, anchorY, duration, easeInOut, autoreverses, repeatForever, delay}, opacityAnimation?: {fromOpacity, toOpacity, duration, easeInOut, autoreverses, repeatForever, delay}, children: [...]}
IMPORTANT: Inside "effectGroup", every child's x/y or cx/cy MUST be local to (0,0) of that effectGroup, not the 338x158 canvas. Place animated background shapes BEFORE "backdropGlass", and place text/"linkButton" AFTER "backdropGlass".
```
