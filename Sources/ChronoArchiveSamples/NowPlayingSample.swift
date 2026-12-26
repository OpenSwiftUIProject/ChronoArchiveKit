import ChronoArchiveKit
import CoreGraphics

extension ChronoSample {
    /// A record that keeps turning without timeline reloads.
    public static func nowPlaying(urlScheme: String = "chronoarchive") -> ChronoSample {
        let id = "now-playing"
        let ink = ChronoColor(light: "#211A14", dark: "#F6EFE6")
        let secondary = ChronoColor(light: "#7D7063", dark: "#C2B3A3")
        let accent: ChronoColor = "#E4572E"
        let next = ChronoVariableAction(documentID: id, key: "track").urlString(scheme: urlScheme)

        func record(x: Double, y: Double, radius r: Double) -> ChronoNode {
            .effectGroup(
                x: x, y: y, width: r * 2, height: r * 2,
                rotationAnimation: .spin(period: 5)
            ) {
                ChronoNode.circle(.init(cx: r, cy: r, radius: r, fill: "#1C1815"))
                for groove in [0.88, 0.74, 0.60, 0.46] {
                    ChronoNode.circle(.init(cx: r, cy: r, radius: r * groove, stroke: "#38312B", lineWidth: 0.8))
                }
                ChronoNode.circle(.init(cx: r, cy: r, radius: r * 0.34, fill: accent))
                // Off-center details make the rotation visible.
                ChronoNode.roundedRect(.init(
                    x: r * 0.86, y: r * 0.74, width: r * 0.28, height: r * 0.05, cornerRadius: 1, fill: "#FCE9DF"
                ))
                ChronoNode.roundedRect(.init(
                    x: r * 0.91, y: r * 0.82, width: r * 0.18, height: r * 0.035, cornerRadius: 1, fill: "#F7B9A2"
                ))
                ChronoNode.circle(.init(cx: r, cy: r, radius: r * 0.045, fill: "#1C1815"))
            }
        }

        func equalizerBars(x: Double, y: Double, barWidth: Double, maxHeight: Double) -> [ChronoNode] {
            let specs: [(dx: Double, minScale: Double, period: Double)] = [
                (0, 0.35, 0.78),
                (barWidth + 3.5, 0.45, 1.06),
                ((barWidth + 3.5) * 2, 0.30, 0.90),
            ]
            return specs.map { item in
                .effectGroup(
                    x: x + item.dx,
                    y: y,
                    width: barWidth,
                    height: maxHeight,
                    scaleAnimation: .init(
                        fromScaleX: 1.0,
                        fromScaleY: item.minScale,
                        toScaleX: 1.0,
                        toScaleY: 1.0,
                        anchorX: 0.5,
                        anchorY: 1.0,
                        duration: item.period * 0.5,
                        easeInOut: true,
                        autoreverses: true,
                        repeatForever: true
                    )
                ) {
                    ChronoNode.roundedRect(.init(
                        x: 0, y: 0, width: barWidth, height: maxHeight,
                        cornerRadius: barWidth * 0.5, fill: accent
                    ))
                }
            }
        }

        let liveActivity = ChronoLiveActivitySpec(
            activityURL: "\(urlScheme)://open?widgetId=\(id)",
            keyColor: accent,
            banner: ChronoLiveActivitySurfaceSpec(width: 374, height: 144) {
                record(x: 232, y: 6, radius: 66)
                ChronoNode.text(.init(
                    text: "Night Drive", x: 18, y: 18, fontSize: 21, weight: .bold, color: ink, maxWidth: 198
                ))
                ChronoNode.text(.init(
                    text: "The Late Trains", x: 18, y: 46, fontSize: 13, color: secondary, maxWidth: 198
                ))
                ChronoNode.text(.init(
                    text: "Track {{track}}", x: 46, y: 77, fontSize: 12.5, weight: .semibold, color: secondary
                ))
                equalizerBars(x: 19, y: 75, barWidth: 4, maxHeight: 16)
                ChronoNode.linkButton(.init(
                    x: 18, y: 102, width: 92, height: 30, label: "Next", icon: .play, fontSize: 12.5,
                    background: accent, foreground: "#FFFFFF", url: next, pressScale: 0.94
                ))
            },
            expanded: ChronoLiveActivitySurfaceSpec(width: 374, height: 148) {
                // Top Leading & Trailing flank the TrueDepth camera cutout (x: 124...250, y: 11...44)
                record(x: 18, y: 12, radius: 14)
                ChronoNode.text(.init(
                    text: "PLAYING", x: 52, y: 19, fontSize: 11, weight: .bold, color: "#C2B3A3", maxWidth: 66
                ))
                equalizerBars(x: 280, y: 17, barWidth: 3.5, maxHeight: 15)
                ChronoNode.text(.init(
                    text: "#{{track}}", x: 304, y: 17, fontSize: 14, weight: .bold, design: .rounded,
                    align: .right, color: accent, maxWidth: 50
                ))
                // Full-width bottom stage
                ChronoNode.text(.init(
                    text: "Night Drive", x: 20, y: 54, fontSize: 18, weight: .bold, color: "#F6EFE6", maxWidth: 230
                ))
                ChronoNode.text(.init(
                    text: "The Late Trains · Vinyl Mix", x: 20, y: 79, fontSize: 12.5, color: "#C2B3A3", maxWidth: 230
                ))
                ChronoNode.progressBar(.init(
                    x: 20, y: 113, width: 224, height: 6, progress: 0.64,
                    trackColor: "#38312B", fillColor: accent
                ))
                ChronoNode.linkButton(.init(
                    x: 262, y: 100, width: 92, height: 32, label: "Next", icon: .play, fontSize: 12.5,
                    background: accent, foreground: "#FFFFFF", url: next, pressScale: 0.94
                ))
            },
            compactLeading: ChronoLiveActivitySurfaceSpec(width: 68, height: 36.67) {
                record(x: 6, y: 6.3, radius: 12)
                ChronoNode.text(.init(
                    text: "#{{track}}", x: 34, y: 11, fontSize: 12, weight: .bold, design: .rounded,
                    color: "#F6EFE6", maxWidth: 30
                ))
            },
            compactTrailing: ChronoLiveActivitySurfaceSpec(width: 46, height: 36.67) {
                equalizerBars(x: 14, y: 11, barWidth: 4, maxHeight: 15)
            },
            minimal: ChronoLiveActivitySurfaceSpec(width: 36, height: 36.67) {
                record(x: 5, y: 5.3, radius: 13)
            }
        )

        return ChronoSample(
            technique: "Repeating rotation",
            summary: "The record is one layer with a repeating rotation. The system keeps it turning on the Home Screen, Lock Screen, and Dynamic Island, so the extension never wakes up to animate it.",
            document: ChronoDocument(
                id: id,
                title: "Now Playing",
                subtitle: "Night Drive by The Late Trains",
                defaultURL: "\(urlScheme)://open?widgetId=\(id)",
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F6F0E7", dark: "#4A3A2F"),
                    ChronoColor(light: "#EADFD0", dark: "#2E241D"),
                ]),
                variables: ["track": 3],
                liveActivity: liveActivity
            ) {
                ChronoTimelineEntry(
                    medium: {
                        record(x: 194, y: -9, radius: 88)
                        ChronoNode.text(.init(
                            text: "Night Drive", x: 18, y: 18, fontSize: 22, weight: .bold, color: ink, maxWidth: 166
                        ))
                        ChronoNode.text(.init(
                            text: "The Late Trains", x: 18, y: 47, fontSize: 13, color: secondary, maxWidth: 166
                        ))
                        ChronoNode.text(.init(
                            text: "Track {{track}}", x: 18, y: 88, fontSize: 12, weight: .medium, color: secondary
                        ))
                        ChronoNode.linkButton(.init(
                            x: 18, y: 110, width: 88, label: "Next", icon: .play, fontSize: 12.5,
                            background: accent, foreground: "#FFFFFF", url: next
                        ))
                    },
                    small: {
                        record(x: 62, y: 58, radius: 60)
                        ChronoNode.text(.init(
                            text: "Night Drive", x: 14, y: 14, fontSize: 17, weight: .bold, color: ink, maxWidth: 130
                        ))
                        ChronoNode.text(.init(
                            text: "Track {{track}}", x: 14, y: 37, fontSize: 12, color: secondary, maxWidth: 130
                        ))
                        ChronoNode.linkButton(.init(
                            x: 14, y: 116, width: 70, height: 28, label: "Next", icon: .play, fontSize: 12,
                            background: accent, foreground: "#FFFFFF", url: next
                        ))
                    }
                )
            }
        )
    }
}
