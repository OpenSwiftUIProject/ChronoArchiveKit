import ChronoArchiveKit
import CoreGraphics

extension ChronoSample {
    /// A setting sun that drifts behind a frosted panel, with a reflection that blurs with distance.
    public static func goldenHour(urlScheme: String = "chronoarchive") -> ChronoSample {
        let id = "golden-hour"
        let sun = ChronoColor(light: "#FFF1C9", dark: "#FFD9A0")
        let sea = ChronoColor(light: "#B9546A", dark: "#3B2A5C")
        let glint = ChronoColor(light: "#FFD9A8", dark: "#F2A27E")

        func sunset(x: Double, y: Double, radius r: Double, travel: Double) -> ChronoNode {
            .effectGroup(
                x: x - r, y: y - r, width: r * 2, height: r * 2,
                offsetAnimation: .drift(from: .zero, to: CGPoint(x: -travel, y: 10), duration: 7)
            ) {
                ChronoNode.circle(.init(cx: r, cy: r, radius: r, fill: sun))
            }
        }

        func reflection(y: Double, width: Double, height: Double, centerX: Double) -> ChronoNode {
            .effectGroup(
                x: 0, y: y, width: width, height: height,
                variableBlur: .init(radius: 9, direction: .topToBottom, isOpaque: true)
            ) {
                ChronoNode.roundedRect(.init(x: 0, y: 0, width: width, height: height, cornerRadius: 0, fill: sea))
                for (index, length) in [58.0, 78, 50, 66].enumerated() {
                    ChronoNode.roundedRect(.init(
                        x: centerX - length / 2, y: 6 + Double(index) * height * 0.23,
                        width: length, height: 4, cornerRadius: 2, fill: glint
                    ))
                }
            }
        }

        func panel(x: Double, y: Double, width: Double, height: Double, timeSize: Double) -> [ChronoNode] {
            [
                .backdropGlass(.init(
                    x: x, y: y, width: width, height: height, cornerRadius: 18, blurRadius: 12, saturation: 1.4,
                    tint: ChronoColor(light: "#8A2F4A40", dark: "#1A123038"),
                    borderColor: ChronoColor(light: "#FFFFFF66", dark: "#FFFFFF2E")
                )),
                .text(.init(text: "Sunset", x: x + 14, y: y + 13, fontSize: 13, weight: .medium, color: "#FFFFFF")),
                .text(.init(text: "18:42", x: x + 13, y: y + 32, fontSize: timeSize, weight: .semibold, color: "#FFFFFF")),
                .text(.init(
                    text: "Baker Beach", x: x + 14, y: y + height - 28, fontSize: 13, color: "#FFFFFF",
                    maxWidth: width - 24
                )),
            ]
        }

        return ChronoSample(
            technique: "Backdrop and variable blur",
            summary: "The panel is a live backdrop layer, so it keeps blurring the sun as it drifts past. The water uses a masked blur that grows toward the bottom edge.",
            document: ChronoDocument(
                id: id,
                title: "Golden Hour",
                subtitle: "Sunset at Baker Beach",
                defaultURL: "\(urlScheme)://open?widgetId=\(id)",
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F2A65A", dark: "#2A2050"),
                    ChronoColor(light: "#E4726A", dark: "#A44A6B"),
                ], endX: 0)
            ) {
                ChronoTimelineEntry(
                    medium: {
                        sunset(x: 246, y: 66, radius: 34, travel: 104)
                        reflection(y: 104, width: 338, height: 54, centerX: 226)
                        panel(x: 14, y: 14, width: 148, height: 130, timeSize: 34)
                    },
                    small: {
                        sunset(x: 118, y: 62, radius: 28, travel: 62)
                        reflection(y: 104, width: 158, height: 54, centerX: 104)
                        panel(x: 12, y: 12, width: 104, height: 112, timeSize: 27)
                    }
                )
            }
        )
    }
}
