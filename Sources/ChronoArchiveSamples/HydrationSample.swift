import ChronoArchiveKit
import CoreGraphics

extension ChronoSample {
    /// Droplets that merge with a pool of water, and a button that logs a glass.
    public static func hydration(urlScheme: String = "chronoarchive") -> ChronoSample {
        let id = "hydration"
        let ink = ChronoColor(light: "#0E2A3F", dark: "#EAF5FC")
        let secondary = ChronoColor(light: "#557489", dark: "#8FB0C4")
        let water = ChronoColor(light: "#2C8BD6", dark: "#3F9FE8")
        let drink = ChronoVariableAction(documentID: id, key: "ml", delta: 250).urlString(scheme: urlScheme)

        func droplet(x: Double, y: Double, radius: Double, rise: Double, duration: Double) -> ChronoNode {
            .effectGroup(
                x: x - radius, y: y - radius, width: radius * 2, height: radius * 2,
                offsetAnimation: .drift(from: .zero, to: CGPoint(x: 0, y: -rise), duration: duration)
            ) {
                ChronoNode.circle(.init(cx: radius, cy: radius, radius: radius, fill: "#FFFFFF"))
            }
        }

        // Blurring white shapes, then thresholding their alpha, fuses neighbours into one liquid outline.
        func liquid(
            x: Double, y: Double, width: Double, height: Double, blur: Double,
            @ChronoNodeBuilder shapes: () -> [ChronoNode]
        ) -> ChronoNode {
            .effectGroup(
                x: x, y: y, width: width, height: height,
                compositingGroup: true,
                blurRadius: blur,
                alphaThreshold: .init(threshold: 0.45, color: water),
                children: shapes
            )
        }

        return ChronoSample(
            technique: "Blur and alpha threshold",
            summary: "White shapes are blurred together, then cut at a fixed alpha and tinted. The droplets join and split because the filters run live on moving layers.",
            document: ChronoDocument(
                id: id,
                title: "Hydration",
                subtitle: "Daily water intake",
                defaultURL: "\(urlScheme)://open?widgetId=\(id)",
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F2F9FD", dark: "#0F2331"),
                    ChronoColor(light: "#DCEEF9", dark: "#0A1822"),
                ], endX: 0),
                variables: ["ml": 1250]
            ) {
                ChronoTimelineEntry(
                    medium: {
                        liquid(x: 186, y: 0, width: 200, height: 200, blur: 8) {
                            ChronoNode.roundedRect(.init(
                                x: 14, y: 124, width: 220, height: 110, cornerRadius: 40, fill: "#FFFFFF"
                            ))
                            droplet(x: 64, y: 120, radius: 19, rise: 78, duration: 3.4)
                            droplet(x: 106, y: 122, radius: 14, rise: 54, duration: 2.6)
                            droplet(x: 86, y: 126, radius: 10, rise: 96, duration: 4.3)
                        }
                        ChronoNode.text(.init(
                            text: "{{ml}} ml", x: 18, y: 18, fontSize: 30, weight: .bold, design: .rounded,
                            color: ink, maxWidth: 176
                        ))
                        ChronoNode.text(.init(
                            text: "of 2000 ml today", x: 18, y: 56, fontSize: 13, color: secondary, maxWidth: 170
                        ))
                        ChronoNode.progressBar(.init(
                            x: 18, y: 82, width: 152, height: 6, stateKey: "ml", maxValue: 2000,
                            trackColor: ChronoColor(light: "#C6DFEF", dark: "#1E3D52"), fillColor: water
                        ))
                        ChronoNode.linkButton(.init(
                            x: 18, y: 110, width: 96, label: "250 ml", icon: .plus, fontSize: 12.5,
                            background: water, foreground: "#FFFFFF", url: drink
                        ))
                    },
                    small: {
                        liquid(x: 76, y: 28, width: 120, height: 170, blur: 6) {
                            ChronoNode.roundedRect(.init(
                                x: 16, y: 100, width: 140, height: 110, cornerRadius: 30, fill: "#FFFFFF"
                            ))
                            droplet(x: 58, y: 98, radius: 14, rise: 52, duration: 3.1)
                            droplet(x: 40, y: 102, radius: 9, rise: 32, duration: 2.4)
                        }
                        ChronoNode.text(.init(
                            text: "{{ml}} ml", x: 14, y: 14, fontSize: 22, weight: .bold, design: .rounded,
                            color: ink, maxWidth: 134
                        ))
                        ChronoNode.text(.init(
                            text: "of 2000 ml", x: 14, y: 42, fontSize: 12, color: secondary, maxWidth: 80
                        ))
                        ChronoNode.linkButton(.init(
                            x: 14, y: 116, width: 72, height: 28, label: "250", icon: .plus, fontSize: 12,
                            background: ink, foreground: ChronoColor(light: "#FFFFFF", dark: "#0E2A3F"), url: drink
                        ))
                    }
                )
            }
        )
    }
}
