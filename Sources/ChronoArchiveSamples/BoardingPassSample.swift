import ChronoArchiveKit
import CoreGraphics

extension ChronoSample {
    /// A pass tilted in 3D, with light sweeping across it.
    public static func boardingPass(urlScheme: String = "chronoarchive") -> ChronoSample {
        let id = "boarding-pass"
        let ink = ChronoColor(light: "#13263B", dark: "#EEF3F8")
        let secondary = ChronoColor(light: "#617287", dark: "#93A3B5")
        let faint: ChronoColor = "#B9D0E8"
        let addBag = ChronoVariableAction(documentID: id, key: "bags").urlString(scheme: urlScheme)

        func pass(x: Double, y: Double, width w: Double, height h: Double, codeSize: Double) -> ChronoNode {
            .effectGroup(
                x: x, y: y, width: w, height: h,
                clipCornerRadius: 12,
                rotation3D: .init(angleDegrees: -24, axisX: 0.2, axisY: 1, axisZ: 0, perspective: 0.7),
                offsetAnimation: .drift(from: CGPoint(x: 0, y: -3), to: CGPoint(x: 0, y: 3), duration: 2.8)
            ) {
                ChronoNode.roundedRect(.init(x: 0, y: 0, width: w, height: h, cornerRadius: 0, fill: "#17497D"))
                ChronoNode.text(.init(text: "SFO", x: 14, y: 14, fontSize: codeSize, weight: .bold, color: "#FFFFFF"))
                ChronoNode.text(.init(
                    text: "HND", x: w - 14, y: 14, fontSize: codeSize, weight: .bold, align: .right, color: "#FFFFFF"
                ))
                ChronoNode.text(.init(text: "Seat", x: 14, y: h - 52, fontSize: 10.5, color: faint))
                ChronoNode.text(.init(text: "14A", x: 14, y: h - 39, fontSize: 15, weight: .semibold, color: "#FFFFFF"))
                ChronoNode.text(.init(text: "Gate", x: w - 14, y: h - 52, fontSize: 10.5, align: .right, color: faint))
                ChronoNode.text(.init(
                    text: "42", x: w - 14, y: h - 39, fontSize: 15, weight: .semibold, align: .right, color: "#FFFFFF"
                ))
                ChronoNode.airmailStripe(.init(
                    x: 0, y: h - 9, width: w, height: 9, primaryColor: "#D8433B", secondaryColor: "#F4F1EA"
                ))
                ChronoNode.effectGroup(
                    x: -60, y: 0, width: 40, height: h,
                    offsetAnimation: .sweep(to: CGPoint(x: w + 100, y: 0), duration: 3.6)
                ) {
                    ChronoNode.roundedRect(.init(
                        x: 0, y: 0, width: 40, height: h, cornerRadius: 0,
                        gradient: ChronoGradient(colors: ["#FFFFFF00", "#FFFFFF4D", "#FFFFFF00"], endY: 0)
                    ))
                }
            }
        }

        return ChronoSample(
            technique: "3D perspective",
            summary: "The pass is flat content under a perspective transform. A clipped highlight sweeps over it while the whole card floats.",
            document: ChronoDocument(
                id: id,
                title: "Boarding Pass",
                subtitle: "San Francisco to Tokyo",
                defaultURL: "\(urlScheme)://open?widgetId=\(id)",
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F4F6F8", dark: "#161D26"),
                    ChronoColor(light: "#DFE6ED", dark: "#0E131A"),
                ], endX: 0),
                variables: ["bags": 1]
            ) {
                ChronoTimelineEntry(
                    medium: {
                        ChronoNode.text(.init(
                            text: "Boards 10:25", x: 18, y: 20, fontSize: 20, weight: .bold, color: ink, maxWidth: 142
                        ))
                        ChronoNode.text(.init(text: "On time", x: 18, y: 47, fontSize: 13, color: secondary))
                        ChronoNode.text(.init(
                            text: "Checked bags: {{bags}}", x: 18, y: 88, fontSize: 12, weight: .medium, color: secondary,
                            maxWidth: 142
                        ))
                        ChronoNode.linkButton(.init(
                            x: 18, y: 110, width: 96, label: "Add bag", icon: .plus, fontSize: 12.5,
                            background: ink, foreground: ChronoColor(light: "#FFFFFF", dark: "#13263B"), url: addBag
                        ))
                        pass(x: 168, y: 24, width: 152, height: 110, codeSize: 24)
                    },
                    small: {
                        pass(x: 14, y: 13, width: 130, height: 92, codeSize: 19)
                        ChronoNode.text(.init(
                            text: "10:25", x: 14, y: 121, fontSize: 17, weight: .bold, color: ink
                        ))
                        ChronoNode.linkButton(.init(
                            x: 74, y: 118, width: 70, height: 28, label: "Bag {{bags}}", icon: .plus, fontSize: 11.5,
                            background: ink, foreground: ChronoColor(light: "#FFFFFF", dark: "#13263B"), url: addBag
                        ))
                    }
                )
            }
        )
    }
}
