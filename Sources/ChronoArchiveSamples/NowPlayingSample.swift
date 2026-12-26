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

        return ChronoSample(
            technique: "Repeating rotation",
            summary: "The record is one layer with a repeating rotation. The system keeps it turning, so the widget extension never wakes up to animate it.",
            document: ChronoDocument(
                id: id,
                title: "Now Playing",
                subtitle: "Night Drive by The Late Trains",
                defaultURL: "\(urlScheme)://open?widgetId=\(id)",
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F6F0E7", dark: "#4A3A2F"),
                    ChronoColor(light: "#EADFD0", dark: "#2E241D"),
                ]),
                variables: ["track": 3]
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
