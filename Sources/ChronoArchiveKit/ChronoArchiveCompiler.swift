import ChronoArchiveCore
import CoreGraphics
import Foundation

// MARK: - ChronoArchiveCompiler

/// Compiles declarative `ChronoDocument` models directly into native `0xD1561A71` `.chrono-timeline` binary archives.
public enum ChronoArchiveCompiler {
    public struct CompileRequest: Sendable {
        public var targetSize: CGSize
        public var family: ChronoWidgetFamily
        public var widgetKind: String
        public var extensionBundleID: String
        public var containerBundleID: String
        public var baseDate: Date
        public var isPlaceholder: Bool
        public var templateAuxiliaryPlist: Data?
        public var templateAppIntents: [ChronoExtractedAppIntent]
        public var templateMetadata: ChronoArchiveMetadata?

        public init(
            targetSize: CGSize = CGSize(width: 338, height: 158),
            family: ChronoWidgetFamily? = nil,
            widgetKind: String = "org.openswiftuiproject.openswiftui.chronoarchivekit.widget",
            extensionBundleID: String = "org.openswiftuiproject.openswiftui.chronoarchivekit.example.extension",
            containerBundleID: String = "org.openswiftuiproject.openswiftui.chronoarchivekit.example",
            baseDate: Date = Date(),
            isPlaceholder: Bool = false,
            templateAuxiliaryPlist: Data? = nil,
            templateAppIntents: [ChronoExtractedAppIntent] = [],
            templateMetadata: ChronoArchiveMetadata? = nil
        ) {
            self.targetSize = targetSize
            self.family = family ?? ChronoWidgetFamily.infer(from: targetSize)
            self.widgetKind = widgetKind
            self.extensionBundleID = extensionBundleID
            self.containerBundleID = containerBundleID
            self.baseDate = baseDate
            self.isPlaceholder = isPlaceholder
            self.templateAuxiliaryPlist = templateAuxiliaryPlist
            self.templateAppIntents = templateAppIntents
            self.templateMetadata = templateMetadata
        }

        /// Builds a `CompileRequest` matching the size, family, kind, auxiliary plist, metadata, and extracted App Intents from a template archive.
        public static func matching(
            template: ChronoExtractedTemplate,
            fallbackKind: String = "org.openswiftuiproject.openswiftui.chronoarchivekit.widget",
            baseDate: Date = Date(),
            isPlaceholder: Bool = false
        ) -> CompileRequest {
            CompileRequest(
                targetSize: template.size,
                family: template.family,
                widgetKind: template.widgetKind ?? fallbackKind,
                baseDate: baseDate,
                isPlaceholder: isPlaceholder,
                templateAuxiliaryPlist: template.auxiliaryPlist,
                templateAppIntents: template.appIntents,
                templateMetadata: template.archiveMetadata
            )
        }
    }

    public struct CompileReport: Sendable {
        public var archiveData: Data
        public var stateCount: Int
        public var uniqueAttachmentCount: Int
        public var entryCount: Int
        public var interactiveHotspotCount: Int
        public var unmatchedAppIntentCount: Int = 0
        public var targetSize: CGSize
    }

    /// Compiles `document` into a complete `0xD1561A71` `.chrono-timeline` binary archive.
    public static func compile(
        document: ChronoDocument,
        request: CompileRequest = .init()
    ) throws -> CompileReport {
        let writer = ChronoArchiveWriter()
        let activeEntries: [ChronoTimelineEntry]
        if request.isPlaceholder {
            activeEntries = [document.entries.first ?? ChronoTimelineEntry(id: "placeholder", offsetSeconds: 0, nodes: [])]
        } else {
            activeEntries = document.entries.isEmpty
                ? [ChronoTimelineEntry(id: "empty", offsetSeconds: 0, nodes: [])]
                : document.entries
        }

        let envPermutations = try ChronoTemplateExtractor.resolveEnvironmentPermutations(
            templateAuxiliaryPlist: request.templateAuxiliaryPlist
        )

        var stateAttachmentIndices: [Int] = []
        var viewMetadataEntries: [[String: Any]] = []
        var identityCounter: UInt32 = 100
        var maxHotspotsInEntry = 0
        var maxUnmatchedAppIntentsInEntry = 0

        for entry in activeEntries {
            let entryURLString = (entry.entryURL ?? document.defaultURL)
                .replacingOccurrences(of: "{{id}}", with: document.id)
            let entryURL = URL(string: entryURLString)
            let resolvedNodes = entry.resolvedNodes(
                for: request.targetSize,
                defaultDesignSize: document.defaultDesignSize,
                variables: document.variables,
                widgetID: document.id
            )

            var cachedByVariant: [ChronoEnvironmentPermutation: (attIndex: Int, hasInteractive: Bool)] = [:]

            for perm in envPermutations {
                let stateResult: (attIndex: Int, hasInteractive: Bool)
                if let cached = cachedByVariant[perm] {
                    stateResult = cached
                } else {
                    var hotspotCount = 0
                    var unmatchedIntentCount = 0
                    let contentItems = try compileDisplayListItems(
                        nodes: resolvedNodes,
                        canvasSize: request.targetSize,
                        background: document.background,
                        drawsBackground: perm.drawsBackground,
                        isDark: perm.isDark,
                        templateAppIntents: request.templateAppIntents,
                        writer: writer,
                        identityCounter: &identityCounter,
                        hotspotCounter: &hotspotCount,
                        unmatchedIntentCounter: &unmatchedIntentCount
                    )
                    maxHotspotsInEntry = max(maxHotspotsInEntry, hotspotCount)
                    maxUnmatchedAppIntentsInEntry = max(maxUnmatchedAppIntentsInEntry, unmatchedIntentCount)

                    let rootItems: [Data]
                    if let entryURL {
                        identityCounter &+= 1
                        let rootURLIdentity = identityCounter
                        let urlPlist = try ChronoTemplateExtractor.encodeWidgetURLModifierPlist(
                            url: entryURL,
                            identity: rootURLIdentity,
                            size: request.targetSize
                        )
                        let urlPlistIndex = writer.addAttachment(urlPlist)
                        let rootModifierItem = DisplayListArchiveBuilder.encodeArchivableModifierItem(
                            factoryID: "WidgetKit.WidgetURLModifier",
                            bplistAttachmentIndex: urlPlistIndex,
                            childItems: contentItems,
                            frame: CGRect(origin: .zero, size: request.targetSize),
                            identity: rootURLIdentity
                        )
                        rootItems = [rootModifierItem]
                    } else {
                        rootItems = contentItems
                    }

                    let stateProtobuf = DisplayListArchiveBuilder.encodeState(
                        size: request.targetSize,
                        rootItems: rootItems
                    )
                    let stateAttIndex = writer.addAttachment(stateProtobuf)
                    let built = (attIndex: stateAttIndex, hasInteractive: hotspotCount > 0)
                    cachedByVariant[perm] = built
                    stateResult = built
                }

                stateAttachmentIndices.append(stateResult.attIndex)

                var metaItem: [String: Any] = [
                    "containsInteractiveControls": stateResult.hasInteractive,
                    "containsPrivacyRedactions": false,
                    "supportsForeground": false,
                ]
                if let entryURL {
                    metaItem["url"] = ["relative": entryURL.absoluteString]
                }
                viewMetadataEntries.append(metaItem)
            }
        }

        let entryDates: [Date] = activeEntries.map { entry in
            request.isPlaceholder
                ? Date.distantPast
                : request.baseDate.addingTimeInterval(TimeInterval(entry.offsetSeconds))
        }

        let auxData = try ChronoTemplateExtractor.buildAuxiliaryDataPlist(
            templateAuxiliaryPlist: request.templateAuxiliaryPlist,
            baseDate: request.baseDate,
            reloadIntervalSeconds: document.reloadIntervalSeconds,
            isPlaceholder: request.isPlaceholder,
            widgetKind: request.widgetKind,
            family: request.family,
            containerBundleID: request.containerBundleID,
            extensionBundleID: request.extensionBundleID,
            entryDates: entryDates,
            viewMetadata: viewMetadataEntries
        )
        let dataAttachmentIndex = writer.addAttachment(auxData, deduplicate: false)

        let templateMeta = request.templateMetadata
        let metadata = ChronoArchiveMetadata(
            majorVersion: templateMeta?.majorVersion ?? 13,
            stateAttachments: stateAttachmentIndices,
            stableIDsAttachment: nil,
            dataAttachment: dataAttachmentIndex,
            archiveID: UUID(),
            deploymentVersion: templateMeta?.deploymentVersion ?? 2,
            linkedOnVersion: templateMeta?.linkedOnVersion,
            encodingStyle: templateMeta?.encodingStyle,
            preferredBundleLanguage: templateMeta?.preferredBundleLanguage ?? "en",
            preferredCompositionLanguage: templateMeta?.preferredCompositionLanguage ?? 0
        )
        let metadataJSON = try JSONEncoder().encode(metadata)
        _ = writer.addAttachment(metadataJSON, deduplicate: false)

        let finalArchive = writer.finalize()
        return CompileReport(
            archiveData: finalArchive,
            stateCount: stateAttachmentIndices.count,
            uniqueAttachmentCount: writer.attachmentCount,
            entryCount: activeEntries.count,
            interactiveHotspotCount: maxHotspotsInEntry,
            unmatchedAppIntentCount: maxUnmatchedAppIntentsInEntry,
            targetSize: request.targetSize
        )
    }

    // MARK: - Recursive Z-Ordered DisplayList Tree Builder

    private static func compileDisplayListItems(
        nodes: [ChronoNode],
        canvasSize: CGSize,
        background: ChronoGradient?,
        drawsBackground: Bool,
        isDark: Bool,
        templateAppIntents: [ChronoExtractedAppIntent],
        writer: ChronoArchiveWriter,
        identityCounter: inout UInt32,
        hotspotCounter: inout Int,
        unmatchedIntentCounter: inout Int
    ) throws -> [Data] {
        var items: [Data] = []
        var pendingStaticBatch: [ChronoNode] = []
        var needsBackgroundFlush = drawsBackground

        func flushStaticBatch() throws {
            guard !pendingStaticBatch.isEmpty || needsBackgroundFlush else { return }
            let layer = try ChronoVectorRenderer.renderStaticBatchLayer(
                nodes: pendingStaticBatch,
                canvasSize: canvasSize,
                background: needsBackgroundFlush ? background : nil,
                isDark: isDark,
                drawsBackground: needsBackgroundFlush
            )
            pendingStaticBatch.removeAll(keepingCapacity: true)
            needsBackgroundFlush = false

            let pngIdx = writer.addAttachment(layer.pngData)
            identityCounter &+= 1
            items.append(DisplayListArchiveBuilder.encodeImageItem(
                pngAttachmentIndex: pngIdx,
                scale: layer.scale,
                pixelSize: layer.pixelSize,
                frame: layer.frame,
                identity: identityCounter,
                seed: 1
            ))
        }

        for node in nodes {
            switch node {
            case .linkButton(let btn):
                try flushStaticBatch()
                let matchedIntent = btn.appIntent.flatMap { matchTemplateIntent($0, in: templateAppIntents) }
                if btn.appIntent != nil && matchedIntent == nil {
                    unmatchedIntentCounter += 1
                }
                let fallbackURL = URL(string: btn.url)
                if matchedIntent != nil || fallbackURL != nil {
                    let button = try ChronoVectorRenderer.renderButtonVisualLayer(btn, isDark: isDark)
                    hotspotCounter += 1
                    let btnPNGIndex = writer.addAttachment(button.pngData)
                    identityCounter &+= 1
                    let btnVisualIdentity = identityCounter
                    let btnLocalFrame = CGRect(origin: .zero, size: button.frame.size)
                    let btnDrawingItem = DisplayListArchiveBuilder.encodeImageItem(
                        pngAttachmentIndex: btnPNGIndex,
                        scale: button.scale,
                        pixelSize: button.pixelSize,
                        frame: btnLocalFrame,
                        identity: btnVisualIdentity,
                        seed: 1
                    )

                    var buttonContent = btnDrawingItem
                    if let scale = btn.effectivePressScale {
                        identityCounter &+= 1
                        let scaleIdentity = identityCounter
                        func scaledButton(_ factor: CGFloat) -> Data {
                            DisplayListArchiveBuilder.encodeScaleTransformItem(
                                scaleX: factor, scaleY: factor, childItems: [btnDrawingItem],
                                frame: btnLocalFrame, identity: scaleIdentity
                            )
                        }
                        identityCounter &+= 1
                        buttonContent = DisplayListArchiveBuilder.encodeInteractivePressStatesItem(
                            normalItems: [scaledButton(1)], pressedItems: [scaledButton(scale)],
                            frame: btnLocalFrame, identity: identityCounter
                        )
                    }

                    identityCounter &+= 1
                    let modifierIdentity = identityCounter
                    let factoryID: String
                    let modifierBplist: Data
                    if let matchedIntent {
                        factoryID = matchedIntent.factoryID
                        modifierBplist = try ChronoTemplateExtractor.retargetArchivableModifierPlist(
                            matchedIntent.factoryPlist,
                            identity: modifierIdentity,
                            size: button.frame.size
                        )
                    } else if let fallbackURL {
                        factoryID = ChronoTemplateExtractor.archivableLinkFactoryID
                        modifierBplist = try ChronoTemplateExtractor.encodeArchivableLinkModifierPlist(
                            url: fallbackURL,
                            identity: modifierIdentity,
                            size: button.frame.size
                        )
                    } else {
                        continue
                    }
                    let modifierBplistIndex = writer.addAttachment(modifierBplist)

                    let modifierItem = DisplayListArchiveBuilder.encodeArchivableModifierItem(
                        factoryID: factoryID,
                        bplistAttachmentIndex: modifierBplistIndex,
                        childItems: [buttonContent],
                        frame: btnLocalFrame,
                        identity: modifierIdentity
                    )

                    identityCounter &+= 1
                    let interactiveWrapperItem = DisplayListArchiveBuilder.encodePropertiesItem(
                        mask: DisplayListArchiveBuilder.archivesInteractiveControlsMask,
                        childItems: [modifierItem],
                        frame: button.frame,
                        identity: identityCounter
                    )
                    items.append(interactiveWrapperItem)
                }

            case .backdropGlass(let glass):
                try flushStaticBatch()
                let glassItem = try compileBackdropGlassItem(
                    glass,
                    isDark: isDark,
                    writer: writer,
                    identityCounter: &identityCounter
                )
                items.append(glassItem)

            case .effectGroup(let group):
                try flushStaticBatch()
                let groupItem = try compileEffectGroupItem(
                    group,
                    isDark: isDark,
                    templateAppIntents: templateAppIntents,
                    writer: writer,
                    identityCounter: &identityCounter,
                    hotspotCounter: &hotspotCounter,
                    unmatchedIntentCounter: &unmatchedIntentCounter
                )
                items.append(groupItem)

            default:
                pendingStaticBatch.append(node)
            }
        }

        try flushStaticBatch()
        return items
    }

    private static func compileBackdropGlassItem(
        _ glass: ChronoNode.BackdropGlassNode,
        isDark: Bool,
        writer: ChronoArchiveWriter,
        identityCounter: inout UInt32
    ) throws -> Data {
        let localSize = CGSize(width: max(1, glass.width), height: max(1, glass.height))
        let localFrame = CGRect(origin: .zero, size: localSize)
        let glassFrame = CGRect(x: glass.x, y: glass.y, width: localSize.width, height: localSize.height)

        identityCounter &+= 1
        let backdropItem = DisplayListArchiveBuilder.encodeBackdropItem(
            scale: 0.5,
            tint: glass.tint.rgba(isDark: isDark),
            blurRadius: CGFloat(glass.blurRadius),
            saturation: glass.saturation,
            frame: localFrame,
            identity: identityCounter,
            seed: 1
        )

        var children: [Data] = [backdropItem]
        if let borderLayer = try ChronoVectorRenderer.renderGlassBorderLayer(glass, isDark: isDark) {
            let borderIdx = writer.addAttachment(borderLayer.pngData)
            identityCounter &+= 1
            children.append(DisplayListArchiveBuilder.encodeImageItem(
                pngAttachmentIndex: borderIdx,
                scale: borderLayer.scale,
                pixelSize: borderLayer.pixelSize,
                frame: localFrame,
                identity: identityCounter,
                seed: 1
            ))
        }

        let maskLayer = try ChronoVectorRenderer.renderRoundedRectMaskLayer(
            size: localSize,
            cornerRadius: CGFloat(glass.cornerRadius)
        )
        let maskIdx = writer.addAttachment(maskLayer.pngData)
        identityCounter &+= 1
        let maskItem = DisplayListArchiveBuilder.encodeImageItem(
            pngAttachmentIndex: maskIdx,
            scale: maskLayer.scale,
            pixelSize: maskLayer.pixelSize,
            frame: localFrame,
            identity: identityCounter,
            seed: 1
        )

        identityCounter &+= 1
        return DisplayListArchiveBuilder.encodeMaskItem(
            maskItems: [maskItem],
            childItems: children,
            frame: glassFrame,
            identity: identityCounter
        )
    }

    private static func matchTemplateIntent(
        _ key: String,
        in intents: [ChronoExtractedAppIntent]
    ) -> ChronoExtractedAppIntent? {
        guard !intents.isEmpty else { return nil }
        if key.isEmpty || key == "*" {
            return intents.first
        }
        if let idx = Int(key), intents.indices.contains(idx) {
            return intents[idx]
        }
        let exact = intents.filter { $0.identifier == key }
        let matches = exact.isEmpty ? intents.filter { $0.identifier?.hasSuffix(".\(key)") == true } : exact
        return matches.first(where: \.isEnabled) ?? matches.first
    }

    private static func compileEffectGroupItem(
        _ group: ChronoNode.EffectGroupNode,
        isDark: Bool,
        templateAppIntents: [ChronoExtractedAppIntent],
        writer: ChronoArchiveWriter,
        identityCounter: inout UInt32,
        hotspotCounter: inout Int,
        unmatchedIntentCounter: inout Int
    ) throws -> Data {
        let localSize = CGSize(width: max(1, group.width), height: max(1, group.height))
        let localFrame = CGRect(origin: .zero, size: localSize)
        let groupFrame = CGRect(x: group.x, y: group.y, width: localSize.width, height: localSize.height)

        let childItems = try compileDisplayListItems(
            nodes: group.children,
            canvasSize: localSize,
            background: nil,
            drawsBackground: false,
            isDark: isDark,
            templateAppIntents: templateAppIntents,
            writer: writer,
            identityCounter: &identityCounter,
            hotspotCounter: &hotspotCounter,
            unmatchedIntentCounter: &unmatchedIntentCounter
        )

        typealias WrapperFn = ([Data], CGRect, UInt32) -> Data
        var wrappers: [WrapperFn] = []

        if group.compositingGroup == true || group.alphaThreshold != nil {
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeCompositingGroupItem(
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let blur = group.blurRadius, blur > 0.05 {
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeBlurFilterItem(
                    radius: CGFloat(blur),
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let vb = group.variableBlur, vb.radius > 0.05 {
            let maskLayer = try ChronoVectorRenderer.renderVariableBlurMaskLayer(
                size: localSize,
                direction: vb.direction
            )
            let maskIdx = writer.addAttachment(maskLayer.pngData)
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeVariableBlurFilterItem(
                    radius: CGFloat(vb.radius),
                    maskPNGAttachmentIndex: maskIdx,
                    maskScale: maskLayer.scale,
                    maskPixelSize: maskLayer.pixelSize,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let at = group.alphaThreshold {
            let rgba = at.color.rgba(isDark: isDark)
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeAlphaThresholdFilterItem(
                    threshold: Float(at.threshold),
                    color: rgba,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let cr = group.clipCornerRadius, cr > 0.1 {
            let maskLayer = try ChronoVectorRenderer.renderRoundedRectMaskLayer(
                size: localSize,
                cornerRadius: CGFloat(cr)
            )
            let maskIdx = writer.addAttachment(maskLayer.pngData)
            identityCounter &+= 1
            let maskItem = DisplayListArchiveBuilder.encodeImageItem(
                pngAttachmentIndex: maskIdx,
                scale: maskLayer.scale,
                pixelSize: maskLayer.pixelSize,
                frame: localFrame,
                identity: identityCounter,
                seed: 1
            )
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeMaskItem(
                    maskItems: [maskItem],
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let r3d = group.rotation3D {
            let maxDim = max(localSize.width, localSize.height)
            let perspDist = maxDim / max(0.1, CGFloat(r3d.perspective))
            let centerPt = CGPoint(x: localSize.width * 0.5, y: localSize.height * 0.5)
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeRotation3DItem(
                    angleDegrees: r3d.angleDegrees,
                    axis: (Float(r3d.axisX), Float(r3d.axisY), Float(r3d.axisZ)),
                    anchorInPoints: centerPt,
                    perspectiveDistance: perspDist,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let op = group.opacityAnimation {
            let anim = op.coreAnimationSpec
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeOpacityAnimationItem(
                    fromOpacity: Float(op.fromOpacity),
                    toOpacity: Float(op.toOpacity),
                    animation: anim,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let sc = group.scaleAnimation {
            let anim = sc.coreAnimationSpec
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeScaleAnimationItem(
                    fromScale: CGSize(width: sc.fromScale, height: sc.fromScale),
                    toScale: CGSize(width: sc.toScale, height: sc.toScale),
                    anchor: CGPoint(x: sc.anchorX, y: sc.anchorY),
                    animation: anim,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let rot = group.rotationAnimation {
            let anim = rot.coreAnimationSpec
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeRotationAnimationItem(
                    fromDegrees: rot.fromDegrees,
                    toDegrees: rot.toDegrees,
                    anchor: CGPoint(x: rot.anchorX, y: rot.anchorY),
                    animation: anim,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if let off = group.offsetAnimation {
            let anim = off.coreAnimationSpec
            wrappers.append { children, frame, id in
                DisplayListArchiveBuilder.encodeOffsetAnimationItem(
                    from: CGSize(width: off.fromX, height: off.fromY),
                    to: CGSize(width: off.toX, height: off.toY),
                    animation: anim,
                    childItems: children,
                    frame: frame,
                    identity: id
                )
            }
        }

        if wrappers.isEmpty {
            identityCounter &+= 1
            return DisplayListArchiveBuilder.encodeCompositingGroupItem(
                childItems: childItems,
                frame: groupFrame,
                identity: identityCounter
            )
        }

        var current = childItems
        for (idx, wrap) in wrappers.enumerated() {
            let targetFrame = (idx == wrappers.count - 1) ? groupFrame : localFrame
            identityCounter &+= 1
            current = [wrap(current, targetFrame, identityCounter)]
        }
        return current[0]
    }
}
