import Foundation

// MARK: - ChronoFXPresets

/// Built-in showcase presets demonstrating continuous 60/120fps `DisplayList` effect animations,
/// `CAFilter` liquid Metaballs, live `CABackdropLayer` frosted glass, `VariableBlurStyle`, and 3D perspective transforms.
public enum ChronoFXPresets {
    public struct Preset: Identifiable, Sendable {
        public var id: String { document.id }
        public var badge: String
        public var operatorSummary: String
        public var summary: String
        public var document: ChronoDocument

        public init(
            badge: String,
            operatorSummary: String,
            summary: String,
            document: ChronoDocument
        ) {
            self.badge = badge
            self.operatorSummary = operatorSummary
            self.summary = summary
            self.document = document
        }
    }

    public static func allPresets(urlScheme: String = "chronoarchive") -> [Preset] {
        [
            interactivePressDeck(urlScheme: urlScheme),
            vinylSpinAndAura(urlScheme: urlScheme),
            liquidMetaball(urlScheme: urlScheme),
            backdropGlassAndVariableBlur(urlScheme: urlScheme),
            holographic3DPerspective(urlScheme: urlScheme),
        ]
    }

    public static func interactivePressDeck(
        urlScheme: String = "chronoarchive",
        intentIdentifier: String = "IncrementChronoCounterIntent"
    ) -> Preset {
        let id = "fx-interactive-press"
        let openURL = "\(urlScheme)://open?widgetId=\(id)"
        func button(
            _ label: String, x: Double, y: Double, color: ChronoColor, link: String? = nil,
            scale: Double? = 0.98, small: Bool = false
        ) -> ChronoNode {
            .linkButton(.init(
                x: x, y: y, width: small ? 134 : 153, height: 63, cornerRadius: 18,
                label: label, icon: .play, fontSize: small ? 14 : 15, background: color,
                url: link.map { "\(openURL)&button=\($0)" } ?? "\(urlScheme)://mutate?widgetId=\(id)&key=count&delta=1",
                pressScale: scale, appIntent: link == nil ? intentIdentifier : nil
            ))
        }

        let document = ChronoDocument(
            id: id, title: "Interactive Press & App Intent",
            subtitle: "Medium 4 Buttons / Small 2 Buttons · Item.states + AppIntent",
            defaultURL: openURL,
            background: ChronoGradient(colors: ["#0B0D12", "#12151E"]),
            variables: ["count": 0]
        ) {
            ChronoTimelineEntry(
                medium: {
                    button("Static Link", x: 12, y: 12, color: "#1285F3", link: "static", scale: nil)
                    button("Link 98%", x: 173, y: 12, color: "#3853C7", link: "link98")
                    button("Intent 98% · {{count}}", x: 12, y: 83, color: "#EB455F")
                    button("Link 90%", x: 173, y: 83, color: "#199E64", link: "link90", scale: 0.90)
                },
                small: {
                    button("Link 98%", x: 12, y: 12, color: "#3853C7", link: "link98", small: true)
                    button("Intent · {{count}}", x: 12, y: 83, color: "#EB455F", small: true)
                }
            )
        }
        return Preset(
            badge: "Item.states Tag 5",
            operatorSummary: "Item.states + Scale(0.98/0.90) + AppIntent",
            summary: "Compare link press scales and increment the counter with an App Intent.",
            document: document
        )
    }

    // MARK: 1. Continuous 60fps Vinyl Spin & Breathing Aura

    public static func vinylSpinAndAura(urlScheme: String = "chronoarchive") -> Preset {
        let id = "fx-vinyl-orbit"

        let vinylDiscChildren: [ChronoNode] = [
            .circle(.init(cx: 52, cy: 52, radius: 47, fill: .solid("#090D16"), stroke: .solid("#334155"), lineWidth: 1.5)),
            .circle(.init(cx: 52, cy: 52, radius: 38, stroke: .solid("#1E293B"), lineWidth: 1.0)),
            .circle(.init(cx: 52, cy: 52, radius: 29, stroke: .solid("#334155"), lineWidth: 1.0)),
            .roundedRect(.init(x: 49, y: 7, width: 6, height: 14, cornerRadius: 3, fill: .solid("#38BDF8"))),
            .circle(.init(cx: 52, cy: 52, radius: 18, fill: .solid("#10B981"), stroke: .solid("#A7F3D0"), lineWidth: 1.5)),
            .text(.init(text: "SIDE A", x: 52, y: 40, fontSize: 6.5, weight: .heavy, align: .center, color: .solid("#022C22"))),
            .circle(.init(cx: 52, cy: 52, radius: 4.5, fill: .solid("#090D16"))),
        ]

        let smallVinylChildren: [ChronoNode] = [
            .circle(.init(cx: 34, cy: 34, radius: 31, fill: .solid("#090D16"), stroke: .solid("#334155"), lineWidth: 1.2)),
            .circle(.init(cx: 34, cy: 34, radius: 23, stroke: .solid("#1E293B"), lineWidth: 1.0)),
            .roundedRect(.init(x: 31.5, y: 5, width: 5, height: 10, cornerRadius: 2.5, fill: .solid("#38BDF8"))),
            .circle(.init(cx: 34, cy: 34, radius: 12, fill: .solid("#10B981"))),
            .circle(.init(cx: 34, cy: 34, radius: 3.2, fill: .solid("#090D16"))),
        ]

        let doc = ChronoDocument(
            id: id,
            title: "60fps Vinyl & Breathing Aura",
            subtitle: "Effect Tag 11: Rotation + Scale + Offset + Opacity repeatForever",
            defaultURL: "\(urlScheme)://open?widgetId=\(id)",
            background: ChronoGradient(colors: [
                ChronoColor(light: "#0F172A", dark: "#090D16"),
                ChronoColor(light: "#1E1B4B", dark: "#131129"),
            ]),
            variables: ["track": 1]
        ) {
            ChronoTimelineEntry(
                medium: {
                    ChronoNode.effectGroup(
                        x: 214, y: 24, width: 110, height: 110,
                        scaleAnimation: .init(fromScale: 0.84, toScale: 1.15, duration: 1.8, easeInOut: true, autoreverses: true, repeatForever: true),
                        opacityAnimation: .init(fromOpacity: 0.25, toOpacity: 0.85, duration: 1.8, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.circle(.init(cx: 55, cy: 55, radius: 48, fill: .solid("#10B98138"), stroke: .solid("#34D399"), lineWidth: 2.0))
                    }
                    ChronoNode.effectGroup(
                        x: 217, y: 27, width: 104, height: 104,
                        rotationAnimation: .init(fromDegrees: 0, toDegrees: 360, duration: 4.2, easeInOut: false, autoreverses: false, repeatForever: true)
                    ) {
                        vinylDiscChildren
                    }
                    ChronoNode.effectGroup(
                        x: 16, y: 14, width: 170, height: 26,
                        offsetAnimation: .init(fromX: 0, fromY: -2.5, toX: 0, toY: 3.0, duration: 1.9, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.badge(.init(
                            text: "✦ Tag 11 · Infinite Loop",
                            x: 0, y: 2, height: 22, fontSize: 10,
                            background: .solid("#10B9812E"),
                            foreground: .solid("#6EE7B7")
                        ))
                    }
                    ChronoNode.text(.init(
                        text: "Midnight Synth #{{track}}",
                        x: 16, y: 48, fontSize: 18, weight: .bold, design: .rounded,
                        color: .solid("#F8FAFC"), maxWidth: 192
                    ))
                    ChronoNode.text(.init(
                        text: "Zero timeline reloads — driven by DisplayList.EffectAnimator",
                        x: 16, y: 73, fontSize: 11, weight: .medium,
                        color: .solid("#94A3B8"), maxWidth: 192, maxLines: 2, lineSpacing: 2.5
                    ))
                    ChronoNode.linkButton(.init(
                        x: 16, y: 114, width: 132, height: 30, cornerRadius: 15,
                        label: "Next Track +1", icon: .play, fontSize: 11.5,
                        background: .solid("#10B981"), foreground: .solid("#022C22"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=track&delta=1"
                    ))
                },
                small: {
                    ChronoNode.effectGroup(
                        x: 72, y: 8, width: 76, height: 76,
                        scaleAnimation: .init(fromScale: 0.84, toScale: 1.15, duration: 1.8, easeInOut: true, autoreverses: true, repeatForever: true),
                        opacityAnimation: .init(fromOpacity: 0.25, toOpacity: 0.85, duration: 1.8, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.circle(.init(cx: 38, cy: 38, radius: 33, fill: .solid("#10B98138"), stroke: .solid("#34D399"), lineWidth: 1.6))
                    }
                    ChronoNode.effectGroup(
                        x: 76, y: 12, width: 68, height: 68,
                        rotationAnimation: .init(fromDegrees: 0, toDegrees: 360, duration: 4.2, easeInOut: false, autoreverses: false, repeatForever: true)
                    ) {
                        smallVinylChildren
                    }
                    ChronoNode.text(.init(
                        text: "60fps\nVinyl #{{track}}",
                        x: 14, y: 20, fontSize: 13.5, weight: .bold, design: .rounded,
                        color: .solid("#F8FAFC"), maxWidth: 60, maxLines: 2
                    ))
                    ChronoNode.effectGroup(
                        x: 14, y: 88, width: 130, height: 20,
                        offsetAnimation: .init(fromX: 0, fromY: -2, toX: 0, toY: 2.5, duration: 1.8, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.text(.init(
                            text: "✦ Effect Tag 11 Loop",
                            x: 0, y: 2, fontSize: 10.5, weight: .semibold,
                            color: .solid("#6EE7B7"), maxWidth: 130
                        ))
                    }
                    ChronoNode.linkButton(.init(
                        x: 14, y: 114, width: 130, height: 28, cornerRadius: 14,
                        label: "Next Track +1", icon: .play, fontSize: 11,
                        background: .solid("#10B981"), foreground: .solid("#022C22"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=track&delta=1"
                    ))
                }
            )
        }

        return Preset(
            badge: "Effect Tag 11",
            operatorSummary: "CodableEffectAnimation + RepeatAnimation",
            summary: "Encodes Offset, Scale, Rotation, and Opacity EffectAnimations with unbounded RepeatAnimation so the host renderer animates layers continuously at 60/120fps.",
            document: doc
        )
    }

    // MARK: 2. Real-Time Liquid Metaball Fusion

    public static func liquidMetaball(urlScheme: String = "chronoarchive") -> Preset {
        let id = "fx-liquid-metaball"

        let doc = ChronoDocument(
            id: id,
            title: "Liquid Metaball Fusion",
            subtitle: "CompositingGroup + Blur + AlphaThreshold + OffsetAnimation",
            defaultURL: "\(urlScheme)://open?widgetId=\(id)",
            background: ChronoGradient(colors: [
                ChronoColor(light: "#090D16", dark: "#070A12"),
                ChronoColor(light: "#111827", dark: "#0F172A"),
            ]),
            variables: ["pulse": 1]
        ) {
            ChronoTimelineEntry(
                medium: {
                    ChronoNode.badge(.init(
                        text: "💧 Tag 9 · Blur + AlphaThreshold",
                        x: 16, y: 14, height: 22, fontSize: 10,
                        background: .solid("#0EA5E92E"),
                        foreground: .solid("#7DD3FC")
                    ))
                    ChronoNode.text(.init(
                        text: "Liquid Metaballs",
                        x: 16, y: 46, fontSize: 18, weight: .bold, design: .rounded,
                        color: .solid("#F8FAFC"), maxWidth: 175
                    ))
                    ChronoNode.text(.init(
                        text: "CAFilter blurs moving alpha fields and snaps contours into coalescing droplets.",
                        x: 16, y: 71, fontSize: 10.5, weight: .medium,
                        color: .solid("#94A3B8"), maxWidth: 176, maxLines: 3, lineSpacing: 2.5
                    ))
                    ChronoNode.roundedRect(.init(
                        x: 196, y: 16, width: 126, height: 126, cornerRadius: 24,
                        fill: .solid("#0F172A"), stroke: .solid("#1E293B"), lineWidth: 1.2
                    ))
                    ChronoNode.effectGroup(
                        x: 196, y: 16, width: 126, height: 126,
                        clipCornerRadius: 24,
                        compositingGroup: true,
                        blurRadius: 10.5,
                        alphaThreshold: .init(threshold: 0.43, color: .solid("#38BDF8"))
                    ) {
                        ChronoNode.effectGroup(
                            x: 35, y: 35, width: 56, height: 56,
                            scaleAnimation: .init(fromScale: 0.88, toScale: 1.12, duration: 2.0, easeInOut: true, autoreverses: true, repeatForever: true)
                        ) {
                            ChronoNode.circle(.init(cx: 28, cy: 28, radius: 22, fill: .solid("#FFFFFF")))
                        }
                        ChronoNode.effectGroup(
                            x: 41, y: 41, width: 44, height: 44,
                            offsetAnimation: .init(fromX: -42, fromY: -8, toX: 42, toY: 8, duration: 2.2, easeInOut: true, autoreverses: true, repeatForever: true)
                        ) {
                            ChronoNode.circle(.init(cx: 22, cy: 22, radius: 15.5, fill: .solid("#FFFFFF")))
                        }
                        ChronoNode.effectGroup(
                            x: 43, y: 43, width: 40, height: 40,
                            offsetAnimation: .init(fromX: 12, fromY: -38, toX: -12, toY: 38, duration: 2.9, easeInOut: true, autoreverses: true, repeatForever: true)
                        ) {
                            ChronoNode.circle(.init(cx: 20, cy: 20, radius: 14, fill: .solid("#FFFFFF")))
                        }
                    }
                    ChronoNode.linkButton(.init(
                        x: 16, y: 116, width: 132, height: 28, cornerRadius: 14,
                        label: "Tap Drop #{{pulse}}", icon: .sparkles, fontSize: 11,
                        background: .solid("#0284C7"), foreground: .solid("#F0F9FF"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=pulse&delta=1"
                    ))
                },
                small: {
                    ChronoNode.effectGroup(
                        x: 10, y: 10, width: 138, height: 96,
                        clipCornerRadius: 18,
                        compositingGroup: true,
                        blurRadius: 9.0,
                        alphaThreshold: .init(threshold: 0.44, color: .solid("#38BDF8"))
                    ) {
                        ChronoNode.effectGroup(
                            x: 45, y: 24, width: 48, height: 48,
                            scaleAnimation: .init(fromScale: 0.90, toScale: 1.10, duration: 1.9, easeInOut: true, autoreverses: true, repeatForever: true)
                        ) {
                            ChronoNode.circle(.init(cx: 24, cy: 24, radius: 17.5, fill: .solid("#FFFFFF")))
                        }
                        ChronoNode.effectGroup(
                            x: 49, y: 28, width: 40, height: 40,
                            offsetAnimation: .init(fromX: -41, fromY: -5, toX: 41, toY: 5, duration: 2.1, easeInOut: true, autoreverses: true, repeatForever: true)
                        ) {
                            ChronoNode.circle(.init(cx: 20, cy: 20, radius: 14, fill: .solid("#FFFFFF")))
                        }
                    }
                    ChronoNode.linkButton(.init(
                        x: 14, y: 114, width: 130, height: 28, cornerRadius: 14,
                        label: "Metaball #{{pulse}}", icon: .sparkles, fontSize: 11,
                        background: .solid("#0284C7"), foreground: .solid("#FFFFFF"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=pulse&delta=1"
                    ))
                }
            )
        }

        return Preset(
            badge: "Liquid CAFilter",
            operatorSummary: "GraphicsFilter.blur + alphaThreshold",
            summary: "Combines CompositingGroup, Gaussian Blur, and AlphaThreshold around animated child layers so overlapping circles stretch and fuse in real time.",
            document: doc
        )
    }

    // MARK: 3. Live CABackdropLayer Glass & VariableBlur

    public static func backdropGlassAndVariableBlur(urlScheme: String = "chronoarchive") -> Preset {
        let id = "fx-glass-varblur"

        let doc = ChronoDocument(
            id: id,
            title: "CABackdrop Glass & VariableBlur",
            subtitle: "Content Tag 11 CABackdropLayer + Filter Tag 18 VariableBlur",
            defaultURL: "\(urlScheme)://open?widgetId=\(id)",
            background: ChronoGradient(colors: [
                ChronoColor(light: "#1E1B4B", dark: "#0F172A"),
                ChronoColor(light: "#311042", dark: "#1E1035"),
            ]),
            variables: ["tap": 1]
        ) {
            ChronoTimelineEntry(
                medium: {
                    ChronoNode.effectGroup(
                        x: 34, y: 24, width: 120, height: 110,
                        offsetAnimation: .init(fromX: -24, fromY: -10, toX: 56, toY: 16, duration: 3.0, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.circle(.init(cx: 42, cy: 48, radius: 36, fill: .solid("#F43F5E")))
                        ChronoNode.circle(.init(cx: 82, cy: 66, radius: 30, fill: .solid("#38BDF8")))
                    }
                    ChronoNode.effectGroup(
                        x: 0, y: 0, width: 338, height: 158,
                        variableBlur: .init(radius: 15, direction: .topToBottom)
                    ) {
                        ChronoNode.circle(.init(cx: 256, cy: 36, radius: 28, fill: .solid("#FB7185")))
                        ChronoNode.circle(.init(cx: 294, cy: 84, radius: 34, fill: .solid("#818CF8")))
                        ChronoNode.circle(.init(cx: 232, cy: 108, radius: 26, fill: .solid("#34D399")))
                        ChronoNode.text(.init(
                            text: "SHARP TOP\nPROGRESSIVE\nVARIABLE\nBLUR MASK",
                            x: 208, y: 18, fontSize: 13.5, weight: .heavy, design: .monospaced,
                            color: .solid("#FFFFFF"), maxWidth: 120, maxLines: 4, lineSpacing: 3
                        ))
                    }
                    ChronoNode.backdropGlass(.init(
                        x: 14, y: 14, width: 184, height: 130,
                        cornerRadius: 20, blurRadius: 16, saturation: 1.65,
                        tint: .solid("#FFFFFF22"), borderColor: .solid("#FFFFFF66")
                    ))
                    ChronoNode.badge(.init(
                        text: "🪟 CABackdrop + VarBlur",
                        x: 26, y: 24, height: 20, fontSize: 9.5,
                        background: .solid("#FFFFFF26"), foreground: .solid("#F8FAFC")
                    ))
                    ChronoNode.text(.init(
                        text: "Live Frosted Glass",
                        x: 26, y: 52, fontSize: 16, weight: .bold, design: .rounded,
                        color: .solid("#FFFFFF"), maxWidth: 160
                    ))
                    ChronoNode.text(.init(
                        text: "Left: live CABackdropLayer.\nRight: alpha-masked VariableBlur.",
                        x: 26, y: 74, fontSize: 10, weight: .medium,
                        color: .solid("#E2E8F0"), maxWidth: 160, maxLines: 2, lineSpacing: 2
                    ))
                    ChronoNode.linkButton(.init(
                        x: 26, y: 106, width: 122, height: 28, cornerRadius: 14,
                        label: "Refract #{{tap}}", icon: .sparkles, fontSize: 11,
                        background: .solid("#FFFFFF"), foreground: .solid("#1E1B4B"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=tap&delta=1"
                    ))
                },
                small: {
                    ChronoNode.effectGroup(
                        x: 12, y: 12, width: 134, height: 92,
                        offsetAnimation: .init(fromX: -24, fromY: -6, toX: 28, toY: 12, duration: 2.4, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        ChronoNode.circle(.init(cx: 38, cy: 42, radius: 26, fill: .solid("#F43F5E")))
                        ChronoNode.circle(.init(cx: 74, cy: 52, radius: 22, fill: .solid("#38BDF8")))
                    }
                    ChronoNode.effectGroup(
                        x: 92, y: 10, width: 56, height: 96,
                        variableBlur: .init(radius: 13, direction: .topToBottom)
                    ) {
                        ChronoNode.circle(.init(cx: 28, cy: 24, radius: 16, fill: .solid("#34D399")))
                        ChronoNode.circle(.init(cx: 32, cy: 66, radius: 20, fill: .solid("#818CF8")))
                        ChronoNode.text(.init(
                            text: "SHARP\nVAR\nBLUR",
                            x: 4, y: 12, fontSize: 10.5, weight: .heavy, design: .monospaced,
                            color: .solid("#FFFFFF"), maxWidth: 50, maxLines: 3, lineSpacing: 2
                        ))
                    }
                    ChronoNode.backdropGlass(.init(
                        x: 12, y: 12, width: 82, height: 92,
                        cornerRadius: 16, blurRadius: 14, saturation: 1.65,
                        tint: .solid("#FFFFFF24"), borderColor: .solid("#FFFFFF66")
                    ))
                    ChronoNode.text(.init(
                        text: "Live\nGlass",
                        x: 20, y: 34, fontSize: 13.5, weight: .bold, design: .rounded,
                        color: .solid("#FFFFFF"), maxWidth: 66, maxLines: 2
                    ))
                    ChronoNode.linkButton(.init(
                        x: 14, y: 114, width: 130, height: 28, cornerRadius: 14,
                        label: "Refract #{{tap}}", icon: .sparkles, fontSize: 11,
                        background: .solid("#FFFFFF"), foreground: .solid("#1E1B4B"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=tap&delta=1"
                    ))
                }
            )
        }

        return Preset(
            badge: "Tag 11 + Tag 18",
            operatorSummary: "CABackdropLayer + VariableBlurStyle",
            summary: "Instantiates a live CABackdropLayer card refracting drifting aurora spheres behind it alongside an alpha-masked progressive VariableBlur panel.",
            document: doc
        )
    }

    // MARK: 4. 3D Perspective Floating Holographic Card

    public static func holographic3DPerspective(urlScheme: String = "chronoarchive") -> Preset {
        let id = "fx-holo-3d"

        let holoCardChildren: [ChronoNode] = [
            .roundedRect(.init(
                x: 0, y: 0, width: 142, height: 112, cornerRadius: 18,
                gradient: ChronoGradient(colors: [
                    .solid("#6366F1"),
                    .solid("#EC4899"),
                    .solid("#F59E0B"),
                ], startX: 0, startY: 0, endX: 1, endY: 1),
                stroke: .solid("#FFFFFFAA"), lineWidth: 1.5
            )),
            .text(.init(text: "HOLO PASS · 2027", x: 14, y: 14, fontSize: 9.5, weight: .heavy, design: .monospaced, color: .solid("#FFFFFFCC"))),
            .text(.init(text: "VIP #0{{mint}}", x: 14, y: 36, fontSize: 20, weight: .heavy, design: .rounded, color: .solid("#FFFFFF"))),
            .text(.init(text: "CATransform3D m34", x: 14, y: 84, fontSize: 9.5, weight: .semibold, color: .solid("#FEF3C7"))),
            .effectGroup(
                x: -60, y: -20, width: 64, height: 152,
                offsetAnimation: .init(fromX: 0, fromY: 0, toX: 230, toY: 0, duration: 2.5, easeInOut: true, autoreverses: false, repeatForever: true)
            ) {
                ChronoNode.roundedRect(.init(x: 0, y: 0, width: 34, height: 152, cornerRadius: 8, fill: .solid("#FFFFFF4A")))
            },
        ]

        let smallHoloCardChildren: [ChronoNode] = [
            .roundedRect(.init(
                x: 0, y: 0, width: 126, height: 88, cornerRadius: 16,
                gradient: ChronoGradient(colors: [
                    .solid("#6366F1"),
                    .solid("#EC4899"),
                    .solid("#F59E0B"),
                ], startX: 0, startY: 0, endX: 1, endY: 1),
                stroke: .solid("#FFFFFFAA"), lineWidth: 1.5
            )),
            .text(.init(text: "HOLO · 2027", x: 12, y: 11, fontSize: 9, weight: .heavy, design: .monospaced, color: .solid("#FFFFFFCC"))),
            .text(.init(text: "VIP #0{{mint}}", x: 12, y: 30, fontSize: 17.5, weight: .heavy, design: .rounded, color: .solid("#FFFFFF"))),
            .text(.init(text: "CATransform3D m34", x: 12, y: 66, fontSize: 8.5, weight: .semibold, color: .solid("#FEF3C7"))),
            .effectGroup(
                x: -50, y: -14, width: 52, height: 120,
                offsetAnimation: .init(fromX: 0, fromY: 0, toX: 205, toY: 0, duration: 2.3, easeInOut: true, autoreverses: false, repeatForever: true)
            ) {
                ChronoNode.roundedRect(.init(x: 0, y: 0, width: 30, height: 120, cornerRadius: 8, fill: .solid("#FFFFFF50")))
            },
        ]

        let doc = ChronoDocument(
            id: id,
            title: "3D Perspective Holo Card",
            subtitle: "Effect Tag 22 _Rotation3DEffect + Clipped Specular Sweep",
            defaultURL: "\(urlScheme)://open?widgetId=\(id)",
            background: ChronoGradient(colors: [
                ChronoColor(light: "#090D16", dark: "#070B14"),
                ChronoColor(light: "#1E1B4B", dark: "#17153B"),
            ]),
            variables: ["mint": 7]
        ) {
            ChronoTimelineEntry(
                medium: {
                    ChronoNode.badge(.init(
                        text: "💎 Tag 22 · CATransform3D",
                        x: 16, y: 14, height: 22, fontSize: 10,
                        background: .solid("#EC48992E"), foreground: .solid("#F9A8D4")
                    ))
                    ChronoNode.text(.init(
                        text: "3D Floating Pass",
                        x: 16, y: 46, fontSize: 18, weight: .bold, design: .rounded,
                        color: .solid("#F8FAFC"), maxWidth: 162
                    ))
                    ChronoNode.text(.init(
                        text: "True m34 foreshortening + levitating OffsetAnimation & foil sweep.",
                        x: 16, y: 71, fontSize: 10.5, weight: .medium,
                        color: .solid("#CBD5E1"), maxWidth: 162, maxLines: 2, lineSpacing: 2.5
                    ))
                    ChronoNode.linkButton(.init(
                        x: 16, y: 114, width: 132, height: 30, cornerRadius: 15,
                        label: "Mint Edition +1", icon: .star, fontSize: 11,
                        background: .solid("#EC4899"), foreground: .solid("#FFFFFF"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=mint&delta=1"
                    ))
                    ChronoNode.effectGroup(
                        x: 180, y: 22, width: 142, height: 112,
                        clipCornerRadius: 18,
                        rotation3D: .init(angleDegrees: -22, axisX: 0.25, axisY: 1.0, axisZ: -0.06, perspective: 0.85),
                        offsetAnimation: .init(fromX: 0, fromY: -5, toX: 0, toY: 5, duration: 2.1, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        holoCardChildren
                    }
                },
                small: {
                    ChronoNode.effectGroup(
                        x: 16, y: 13, width: 126, height: 88,
                        clipCornerRadius: 16,
                        rotation3D: .init(angleDegrees: -22, axisX: 0.25, axisY: 1.0, axisZ: -0.05, perspective: 0.85),
                        offsetAnimation: .init(fromX: 0, fromY: -4.5, toX: 0, toY: 4.5, duration: 2.0, easeInOut: true, autoreverses: true, repeatForever: true)
                    ) {
                        smallHoloCardChildren
                    }
                    ChronoNode.linkButton(.init(
                        x: 14, y: 114, width: 130, height: 28, cornerRadius: 14,
                        label: "Mint #0{{mint}}", icon: .star, fontSize: 11,
                        background: .solid("#EC4899"), foreground: .solid("#FFFFFF"),
                        url: "\(urlScheme)://mutate?widgetId=\(id)&key=mint&delta=1"
                    ))
                }
            )
        }

        return Preset(
            badge: "3D Perspective",
            operatorSummary: "_Rotation3DEffect (Tag 22) + Foil Sweep",
            summary: "Applies DisplayList's 3D perspective transform (m34 foreshortening) combined with vertical levitation and a clipped continuous specular shimmer sweep.",
            document: doc
        )
    }
}
