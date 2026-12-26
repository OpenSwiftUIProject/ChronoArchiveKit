import ChronoArchiveKit
import CoreGraphics

extension ChronoSample {
    /// Large buttons that shrink while pressed, one of which can count without opening the app.
    ///
    /// Pass the type name of an intent seeded with `ChronoIntentSeedButton` as `appIntent`. Without a matching
    /// intent, the count button falls back to its URL and opens the app.
    public static func pushUps(urlScheme: String = "chronoarchive", appIntent: String? = nil) -> ChronoSample {
        let id = "push-ups"
        let ink = ChronoColor(light: "#1B2416", dark: "#F1F6EC")
        let secondary = ChronoColor(light: "#64705B", dark: "#A3B098")
        let accent = ChronoColor(light: "#3F7D20", dark: "#8FD14F")
        let onAccent = ChronoColor(light: "#FFFFFF", dark: "#16240B")
        let quiet = ChronoColor(light: "#DCE6D3", dark: "#2F3B27")
        let openURL = "\(urlScheme)://open?widgetId=\(id)"

        func addButton(x: Double, y: Double, width: Double, height: Double) -> ChronoNode {
            .linkButton(.init(
                x: x, y: y, width: width, height: height, cornerRadius: 16,
                label: "10", icon: .plus, fontSize: 17, background: accent, foreground: onAccent,
                url: ChronoVariableAction(documentID: id, key: "count", delta: 10).urlString(scheme: urlScheme),
                pressScale: 0.94, appIntent: appIntent
            ))
        }

        let liveActivity = ChronoLiveActivitySpec(
            activityURL: openURL,
            keyColor: "#8FD14F",
            banner: ChronoLiveActivitySurfaceSpec(width: 374, height: 140) {
                ChronoNode.text(.init(
                    text: "{{count}}", x: 20, y: 18, fontSize: 54, weight: .bold, design: .rounded,
                    color: ink, maxWidth: 160
                ))
                ChronoNode.text(.init(
                    text: "of 100 push-ups", x: 21, y: 84, fontSize: 13, color: secondary, maxWidth: 160
                ))
                ChronoNode.progressBar(.init(
                    x: 20, y: 112, width: 176, height: 8, stateKey: "count", maxValue: 100,
                    trackColor: quiet, fillColor: accent
                ))
                addButton(x: 216, y: 26, width: 138, height: 88)
            },
            expanded: ChronoLiveActivitySurfaceSpec(width: 374, height: 146) {
                ChronoNode.text(.init(
                    text: "PUSH-UPS", x: 20, y: 18, fontSize: 11, weight: .bold, color: "#8FD14F", maxWidth: 96
                ))
                ChronoNode.text(.init(
                    text: "{{count}}/100", x: 264, y: 16, fontSize: 14, weight: .bold, design: .rounded,
                    align: .right, color: "#F1F6EC", maxWidth: 90
                ))
                ChronoNode.text(.init(
                    text: "{{count}} reps completed", x: 20, y: 56, fontSize: 18, weight: .bold,
                    color: "#F1F6EC", maxWidth: 210
                ))
                ChronoNode.progressBar(.init(
                    x: 20, y: 96, width: 210, height: 8, stateKey: "count", maxValue: 100,
                    trackColor: "#2F3B27", fillColor: "#8FD14F"
                ))
                addButton(x: 248, y: 56, width: 106, height: 68)
            },
            compactLeading: ChronoLiveActivitySurfaceSpec(width: 60, height: 36.67) {
                ChronoNode.circle(.init(cx: 15, cy: 18.3, radius: 6, fill: "#8FD14F"))
                ChronoNode.text(.init(
                    text: "REPS", x: 26, y: 12, fontSize: 10.5, weight: .bold, color: "#F1F6EC", maxWidth: 32
                ))
            },
            compactTrailing: ChronoLiveActivitySurfaceSpec(width: 52, height: 36.67) {
                ChronoNode.text(.init(
                    text: "{{count}}", x: 4, y: 10.5, fontSize: 13.5, weight: .bold, design: .rounded,
                    align: .right, color: "#8FD14F", maxWidth: 40
                ))
            },
            minimal: ChronoLiveActivitySurfaceSpec(width: 36, height: 36.67) {
                ChronoNode.text(.init(
                    text: "{{count}}", x: 2, y: 11, fontSize: 11.5, weight: .bold, design: .rounded,
                    align: .center, color: "#8FD14F", maxWidth: 32
                ))
            }
        )

        return ChronoSample(
            technique: "Pressed state",
            summary: "The archive stores a normal and a pressed version of each button, and the system switches between them on touch. An App Intent lets the count change from the Home Screen or Live Activity without opening the app.",
            document: ChronoDocument(
                id: id,
                title: "Push-Ups",
                subtitle: "Daily push-up count",
                defaultURL: openURL,
                background: ChronoGradient(colors: [
                    ChronoColor(light: "#F5F8F1", dark: "#1C2417"),
                    ChronoColor(light: "#E9F0E2", dark: "#141B10"),
                ], endX: 0),
                variables: ["count": 40],
                liveActivity: liveActivity
            ) {
                ChronoTimelineEntry(
                    medium: {
                        ChronoNode.text(.init(
                            text: "{{count}}", x: 18, y: 26, fontSize: 60, weight: .bold, design: .rounded,
                            color: ink, maxWidth: 140
                        ))
                        ChronoNode.text(.init(
                            text: "of 100 push-ups", x: 19, y: 102, fontSize: 13, color: secondary, maxWidth: 140
                        ))
                        addButton(x: 176, y: 14, width: 148, height: 74)
                        ChronoNode.linkButton(.init(
                            x: 176, y: 98, width: 148, height: 46, cornerRadius: 16,
                            label: "History", fontSize: 14, background: quiet, foreground: ink,
                            url: "\(openURL)&page=history", pressScale: 0.94
                        ))
                    },
                    small: {
                        ChronoNode.text(.init(
                            text: "{{count}}", x: 14, y: 10, fontSize: 44, weight: .bold, design: .rounded,
                            color: ink, maxWidth: 130
                        ))
                        ChronoNode.text(.init(
                            text: "of 100 push-ups", x: 15, y: 64, fontSize: 12, color: secondary, maxWidth: 130
                        ))
                        addButton(x: 14, y: 92, width: 130, height: 52)
                    }
                )
            }
        )
    }
}
