import ChronoArchiveCore
#if canImport(Darwin)
import ChronoArchiveExtension
@testable import ChronoArchiveKit
import ChronoArchiveSamples
import CoreGraphics
#endif
import Foundation
import Testing

@Suite("ChronoArchiveKit Suite")
struct ChronoArchiveKitTests {
    // MARK: - 1. 0xD1561A71 Container & Reader Validation

    @Test("Archive writer enforces 8-byte alignment, trailer magic, and SHA-256 deduplication")
    func archiveContainerRoundTripAndDeduplication() throws {
        let writer = ChronoArchiveWriter()
        let payloadA = Data("hello-chrono-archive".utf8)
        let payloadB = Data([0x01, 0x02, 0x03, 0x04, 0x05])

        let idx0 = writer.addAttachment(payloadA)
        let idxDup = writer.addAttachment(payloadA, deduplicate: true)
        let idxForced = writer.addAttachment(payloadA, deduplicate: false)
        let idxB = writer.addAttachment(payloadB)

        #expect(idx0 == 0)
        #expect(idxDup == 0)
        #expect(idxForced == 1)
        #expect(idxB == 2)

        let meta = ChronoArchiveMetadata(
            majorVersion: 13,
            stateAttachments: [idx0, idxB],
            dataAttachment: idxForced
        )
        let metaBytes = try JSONEncoder().encode(meta)
        let metaIdx = writer.addAttachment(metaBytes, deduplicate: false)
        #expect(metaIdx == 3)
        #expect(writer.attachmentCount == 4)

        let archive = writer.finalize()
        #expect(archive.count.isMultiple(of: 8))
        #expect(ChronoArchiveReader.isValidArchive(archive))

        let reader = try ChronoArchiveReader(data: archive)
        #expect(reader.entries.count == 4)
        for entry in reader.entries {
            #expect(entry.offset >= 16)
            #expect(entry.offset.isMultiple(of: 16))
        }
        #expect(try reader.attachmentData(at: idx0) == payloadA)
        #expect(try reader.attachmentData(at: idxB) == payloadB)
        #expect(try reader.decodeMetadata() == meta)
    }

    @Test("Archive reader rejects truncated, unaligned, or wrong-magic payloads")
    func archiveReaderRejectsMalformedInputs() {
        #expect(!ChronoArchiveReader.isValidArchive(Data([0x00, 0x01, 0x02])))

        var unaligned = Data(repeating: 0, count: 25)
        #expect(throws: ChronoArchiveError.unalignedArchiveSize(25)) {
            _ = try ChronoArchiveReader(data: unaligned)
        }

        unaligned = Data(repeating: 0, count: 32)
        #expect(!ChronoArchiveReader.isValidArchive(unaligned))

        // Crafted overflow entry (offset = UInt64.max, size = UInt64.max, count = 1, magic = 0xD1561A71)
        var overflowArchive = Data(repeating: 0, count: 16)
        var maxU64 = UInt64.max.littleEndian
        withUnsafeBytes(of: &maxU64) { overflowArchive.append(contentsOf: $0) }
        withUnsafeBytes(of: &maxU64) { overflowArchive.append(contentsOf: $0) }
        var oneU32 = UInt32(1).littleEndian
        var magicU32 = ChronoArchiveWriter.archiveMagic.littleEndian
        withUnsafeBytes(of: &oneU32) { overflowArchive.append(contentsOf: $0) }
        withUnsafeBytes(of: &magicU32) { overflowArchive.append(contentsOf: $0) }
        #expect(!ChronoArchiveReader.isValidArchive(overflowArchive))
    }

    // MARK: - 2. DisplayList Protobuf Wire Format Invariants

    @Test("ResolvedColor converts sRGB components to IEC 61966-2-1 linear space")
    func resolvedColorLinearSRGBConversion() throws {
        let midGray = ChronoRGBA(hex: "#808080")
        let encoded = DisplayListArchiveBuilder.encodeResolvedColor(midGray)
        let fields = try #require(ChronoProtobufReader.decodeFields(from: encoded))

        let rLinear = try #require(fields.first(where: { $0.tag == 1 })?.value.floatValue)
        let gLinear = try #require(fields.first(where: { $0.tag == 2 })?.value.floatValue)
        let bLinear = try #require(fields.first(where: { $0.tag == 3 })?.value.floatValue)

        // sRGB 128/255 (~0.50196) converts to ~0.21586 in linear sRGB (not 0.502).
        #expect(abs(rLinear - 0.21586) < 0.002)
        #expect(abs(gLinear - 0.21586) < 0.002)
        #expect(abs(bLinear - 0.21586) < 0.002)
        // Opaque alpha == 1.0 is omitted in compact ResolvedColor messages.
        #expect(fields.first(where: { $0.tag == 4 }) == nil)
    }

    @Test("Infinite non-reversing RepeatAnimation emits 0-byte Tag 5 presence message (0x2A 0x00)")
    func infiniteLinearCodableAnimationWireFormat() throws {
        let spec = ChronoAnimationSpec.infiniteLinear(duration: 4.2)
        let encoded = DisplayListArchiveBuilder.encodeCodableAnimation(spec)
        let fields = try #require(ChronoProtobufReader.decodeFields(from: encoded))

        // Tag 1: BezierAnimation, Tag 5: RepeatAnimation (empty 0-byte message -> repeatCount = nil, autoreverses = false)
        let bezierField = try #require(fields.first(where: { $0.tag == 1 }))
        if case .lengthDelimited(let bezierBytes) = bezierField.value {
            let sub = try #require(ChronoProtobufReader.decodeFields(from: bezierBytes))
            #expect(sub.first(where: { $0.tag == 1 }) != nil)
            #expect(sub.first(where: { $0.tag == 2 }) == nil) // linear omits CubicSolver
        } else {
            Issue.record("Expected length-delimited BezierAnimation at tag 1.")
        }

        let repeatField = try #require(fields.first(where: { $0.tag == 5 }))
        #expect(repeatField.value == .lengthDelimited(Data()))
    }

    @Test("DisplayList effect and content builders emit expected outer tags")
    func displayListOperatorTags() throws {
        let frame = CGRect(x: 10, y: 20, width: 100, height: 80)
        let backdrop = DisplayListArchiveBuilder.encodeBackdropItem(
            blurRadius: 16,
            saturation: 1.6,
            frame: frame,
            identity: 101
        )
        let backdropFields = try #require(ChronoProtobufReader.decodeFields(from: backdrop))
        // Item Tag 1 = Content, Tag 3 = Frame, Tag 4 = Identity
        #expect(backdropFields.contains(where: { $0.tag == 1 }))
        #expect(backdropFields.contains(where: { $0.tag == 3 }))
        #expect(backdropFields.contains(where: { $0.tag == 4 && $0.value == .varint(101) }))

        let rotAnim = DisplayListArchiveBuilder.encodeRotationAnimationItem(
            fromDegrees: 0,
            toDegrees: 360,
            animation: .infiniteLinear(duration: 3.0),
            childItems: [backdrop],
            frame: frame,
            identity: 102
        )
        let rotFields = try #require(ChronoProtobufReader.decodeFields(from: rotAnim))
        // Item Tag 2 = Effect
        let effectField = try #require(rotFields.first(where: { $0.tag == 2 }))
        if case .lengthDelimited(let effectBytes) = effectField.value,
           let effectSub = ChronoProtobufReader.decodeFields(from: effectBytes),
           let valueField = effectSub.first(where: { $0.tag == 1 }),
           case .lengthDelimited(let valBytes) = valueField.value,
           let valSub = ChronoProtobufReader.decodeFields(from: valBytes) {
            // Effect.Value Tag 11 = CodableEffectAnimation
            #expect(valSub.contains(where: { $0.tag == 11 }))
        } else {
            Issue.record("Failed to decode Effect.Value Tag 11 from RotationAnimation item.")
        }
    }

    @Test("Backdrop, blur, and variableBlur builders encode BlurStyle isOpaque and dither flags")
    func blurStyleOpaqueAndDitherWireFormat() throws {
        func messages(_ data: Data, _ tags: UInt64...) -> [Data] {
            tags.reduce([data]) { current, tag in
                current.flatMap { message in
                    (ChronoProtobufReader.decodeFields(from: message) ?? []).compactMap { field -> Data? in
                        guard field.tag == tag, case .lengthDelimited(let bytes) = field.value else { return nil }
                        return bytes
                    }
                }
            }
        }

        let frame = CGRect(x: 0, y: 0, width: 120, height: 60)
        let child = DisplayListArchiveBuilder.encodeColorFillItem(color: .white, frame: frame, identity: 1)

        // Backdrop defaults to opaque + dithered blur (matching SwiftUI Material).
        let defaultBackdrop = DisplayListArchiveBuilder.encodeBackdropItem(
            blurRadius: 16, saturation: 1.6, frame: frame, identity: 10
        )
        let defaultBackdropBlur = try #require(messages(defaultBackdrop, 1, 1, 11, 3, 1).first)
        let defaultBackdropFields = try #require(ChronoProtobufReader.decodeFields(from: defaultBackdropBlur))
        #expect(defaultBackdropFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(defaultBackdropFields.first(where: { $0.tag == 3 })?.value == .varint(1))

        let softBackdrop = DisplayListArchiveBuilder.encodeBackdropItem(
            blurRadius: 16, blurIsOpaque: false, blurDither: false, saturation: 1.6, frame: frame, identity: 11
        )
        let softBackdropBlur = try #require(messages(softBackdrop, 1, 1, 11, 3, 1).first)
        let softBackdropFields = try #require(ChronoProtobufReader.decodeFields(from: softBackdropBlur))
        #expect(softBackdropFields.first(where: { $0.tag == 2 }) == nil)
        #expect(softBackdropFields.first(where: { $0.tag == 3 }) == nil)

        // Effect blur defaults to non-opaque/non-dithered and encodes Field 2 & Field 3 when enabled.
        let opaqueBlur = DisplayListArchiveBuilder.encodeBlurFilterItem(
            radius: 10, isOpaque: true, dither: true, childItems: [child], frame: frame, identity: 20
        )
        let opaqueBlurMsg = try #require(messages(opaqueBlur, 2, 1, 9, 1).first)
        let opaqueBlurFields = try #require(ChronoProtobufReader.decodeFields(from: opaqueBlurMsg))
        #expect(opaqueBlurFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(opaqueBlurFields.first(where: { $0.tag == 3 })?.value == .varint(1))

        let defaultBlur = DisplayListArchiveBuilder.encodeBlurFilterItem(
            radius: 10, childItems: [child], frame: frame, identity: 21
        )
        let defaultBlurMsg = try #require(messages(defaultBlur, 2, 1, 9, 1).first)
        let defaultBlurFields = try #require(ChronoProtobufReader.decodeFields(from: defaultBlurMsg))
        #expect(defaultBlurFields.first(where: { $0.tag == 2 }) == nil)
        #expect(defaultBlurFields.first(where: { $0.tag == 3 }) == nil)

        // VariableBlur encodes Field 2 & Field 3 when enabled.
        let opaqueVarBlur = DisplayListArchiveBuilder.encodeVariableBlurFilterItem(
            radius: 14, isOpaque: true, dither: true,
            maskPNGAttachmentIndex: 0, maskScale: 2, maskPixelSize: CGSize(width: 240, height: 120),
            childItems: [child], frame: frame, identity: 30
        )
        let opaqueVarBlurMsg = try #require(messages(opaqueVarBlur, 2, 1, 9, 18).first)
        let opaqueVarBlurFields = try #require(ChronoProtobufReader.decodeFields(from: opaqueVarBlurMsg))
        #expect(opaqueVarBlurFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(opaqueVarBlurFields.first(where: { $0.tag == 3 })?.value == .varint(1))
    }

    @Test("Pressed state scales around the center and shares the normal drawing")
    func interactiveStatesAndAffineScaleWireFormat() throws {
        func messages(_ data: Data, _ tags: UInt64...) -> [Data] {
            tags.reduce([data]) { messages, tag in
                messages.flatMap { message in
                    (ChronoProtobufReader.decodeFields(from: message) ?? []).compactMap { field -> Data? in
                        guard field.tag == tag, case .lengthDelimited(let bytes) = field.value else { return nil }
                        return bytes
                    }
                }
            }
        }

        let frame = CGRect(x: 0, y: 0, width: 155, height: 65)
        let drawing = DisplayListArchiveBuilder.encodeColorFillItem(color: .white, frame: frame, identity: 1)
        let scaled = DisplayListArchiveBuilder.encodeScaleTransformItem(
            scaleX: 0.98, scaleY: 0.98, childItems: [drawing], frame: frame, identity: 2
        )
        let item = DisplayListArchiveBuilder.encodeInteractivePressStatesItem(
            normalItems: [drawing], pressedItems: [scaled], frame: frame, identity: 3
        )
        let entries = messages(item, 5, 1)
        try #require(entries.count == 2)
        #expect(messages(entries[0], 1, 1) == [DisplayListArchiveBuilder.boolFalseStateHash])
        #expect(messages(entries[1], 1, 1) == [DisplayListArchiveBuilder.boolTrueStateHash])
        #expect(messages(entries[0], 2, 1) == [drawing])
        #expect(messages(entries[1], 2, 1, 2, 2, 1) == [drawing])
        let affine = try #require(messages(entries[1], 2, 1, 2, 1, 7).first)
        let fields = try #require(ChronoProtobufReader.decodeFields(from: affine))
        for (tag, expected) in [(1, 0.98), (4, 0.98), (5, 1.55), (6, 0.65)] {
            let value = try #require(fields.first { $0.tag == UInt64(tag) }?.value.floatValue)
            #expect(abs(value - CGFloat(expected)) < 0.0005)
        }
    }

    // MARK: - 3. Live Activity (.activity-archive) Composite Metadata Extraction (Apple + Linux)

    @Test("Live Activity template extractor parses 72-state CompositeViewStates JSON and preserves system tokens on splice")
    func liveActivityTemplateExtractorParsesAndSplices72StateCompositeMetadata() throws {
        let writer = ChronoArchiveWriter()
        let bannerState = DisplayListArchiveBuilder.encodeState(size: CGSize(width: 370, height: 144), rootItems: [])
        let expandedState = DisplayListArchiveBuilder.encodeState(size: CGSize(width: 370, height: 156), rootItems: [])
        let compactLeadState = DisplayListArchiveBuilder.encodeState(size: CGSize(width: 62, height: 36.6667), rootItems: [])
        let compactTrailState = DisplayListArchiveBuilder.encodeState(size: CGSize(width: 54, height: 36.6667), rootItems: [])
        let minimalState = DisplayListArchiveBuilder.encodeState(size: CGSize(width: 36, height: 36.6667), rootItems: [])

        let bannerIdx = writer.addAttachment(bannerState)
        let expandedIdx = writer.addAttachment(expandedState)
        let leadIdx = writer.addAttachment(compactLeadState)
        let trailIdx = writer.addAttachment(compactTrailState)
        let minIdx = writer.addAttachment(minimalState)

        // Build alternating-array viewEntryMetadataByViewIndex for 24 left states
        var leftArray: [Any] = []
        for idx in 0..<24 {
            leftArray.append(idx)
            leftArray.append([
                "archivedFamily": 1,
                "containsPrivacyRedactions": false,
                "customSystemToken": "keep-left-\(idx)",
                "metrics": [
                    "bounds": [[0.0, 0.0], [370.0, 144.0]],
                    "cornerRadius": 23.5,
                ],
            ] as [String: Any])
        }

        // Build dictionary viewEntryMetadataByViewIndex for 48 right states (4 Jindo slots × 12 perms)
        var rightDict: [String: Any] = [:]
        let slotSizes: [(Double, Double, Double)] = [
            (370.0, 156.0, 48.0),
            (62.0, 36.6667, 18.3333),
            (54.0, 36.6667, 18.3333),
            (36.0, 36.6667, 18.3333),
        ]
        for slot in 0..<4 {
            let (w, h, cr) = slotSizes[slot]
            for perm in 0..<12 {
                let localIdx = slot * 12 + perm
                rightDict["\(localIdx)"] = [
                    "archivedFamily": 1,
                    "containsPrivacyRedactions": false,
                    "metrics": [
                        "bounds": [[0.0, 0.0], [w, h]],
                        "cornerRadius": cr,
                    ],
                ] as [String: Any]
            }
        }

        let compositeRoot: [String: Any] = [
            "payloadID": "NowPlayingPayload",
            "isAlerting": true,
            "isChatty": false,
            "startViewIndexForRight": 24,
            "left": [
                "id": "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
                "archivedFamily": 1,
                "viewTags": [["listItem": [String: Any]()]],
                "environment": [
                    "_widgetDisplayProperties": [["colorGamut": 0, "scale": 3.0]],
                    "colorScheme": ["light", "dark"],
                    "isLuminanceReduced": [["rawValue": true], ["rawValue": false]],
                    "redactionReasons": [0, 2, 1],
                    "widgetRenderScheme": [
                        ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                        ["backgroundViewPolicy": 1, "renderingMode": ["mode": 2]],
                    ],
                ],
                "viewEntryMetadataByViewIndex": leftArray,
            ],
            "right": [
                "environment": [
                    "colorScheme": ["dark"],
                    "isLuminanceReduced": [["rawValue": true], ["rawValue": false]],
                    "redactionReasons": [0, 2, 1],
                    "widgetRenderScheme": [
                        ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                        ["backgroundViewPolicy": 1, "renderingMode": ["mode": 2]],
                    ],
                ],
                "viewEntryMetadataByViewIndex": rightDict,
                "widgetURL": "chronoarchive://activity/template",
            ],
        ]

        let auxJSON = try JSONSerialization.data(withJSONObject: compositeRoot, options: [.sortedKeys])
        let auxAttIdx = writer.addAttachment(auxJSON, deduplicate: false)

        let stateAttachments =
            Array(repeating: bannerIdx, count: 24)
            + Array(repeating: expandedIdx, count: 12)
            + Array(repeating: leadIdx, count: 12)
            + Array(repeating: trailIdx, count: 12)
            + Array(repeating: minIdx, count: 12)
        let meta = ChronoArchiveMetadata(majorVersion: 13, stateAttachments: stateAttachments, dataAttachment: auxAttIdx)
        _ = writer.addAttachment(try JSONEncoder().encode(meta), deduplicate: false)
        let archiveData = writer.finalize()

        #expect(ChronoLiveActivityTemplateExtractor.isLiveActivityArchive(archiveData))
        #expect(!ChronoLiveActivityTemplateExtractor.isLiveActivityArchive(Data([0x01, 0x02])))

        let extracted = try #require(ChronoLiveActivityTemplateExtractor.extract(from: archiveData))
        #expect(extracted.activityID == "E621E1F8-C36C-495A-93FC-0C247A3E6E5F")
        #expect(extracted.payloadID == "NowPlayingPayload")
        #expect(extracted.isAlerting)
        #expect(!extracted.isChatty)
        #expect(extracted.startViewIndexForRight == 24)
        #expect(extracted.hasDynamicIsland)
        #expect(extracted.leftPermutations.count == 24)
        #expect(extracted.rightPermutations.count == 12)
        #expect(extracted.leftPermutations.filter(\.isDark).count == 12)
        #expect(extracted.leftPermutations.filter(\.drawsBackground).count == 12)
        #expect(extracted.leftPermutations.filter(\.isPrivacyRedacted).count == 8)
        #expect(extracted.leftPermutations.filter(\.isPlaceholderRedacted).count == 8)
        #expect(extracted.rightPermutations.filter(\.isDark).count == 12)
        #expect(abs((extracted.surfaceSizes[.lockScreenBanner]?.width ?? 0) - 370) < 0.01)
        #expect(abs((extracted.surfaceSizes[.dynamicIslandExpanded]?.height ?? 0) - 156) < 0.01)
        #expect(abs((extracted.surfaceSizes[.dynamicIslandCompactLeading]?.width ?? 0) - 62) < 0.01)
        #expect(abs((extracted.surfaceSizes[.dynamicIslandCompactTrailing]?.width ?? 0) - 54) < 0.01)
        #expect(abs((extracted.surfaceSizes[.dynamicIslandMinimal]?.width ?? 0) - 36) < 0.01)
        #expect(extracted.jindoWidgetURL == "chronoarchive://activity/template")

        let spliced = try ChronoLiveActivityTemplateExtractor.buildCompositeMetadataJSON(
            templateAuxiliaryJSON: extracted.auxiliaryJSON,
            activityID: extracted.activityID ?? "fallback",
            payloadID: extracted.payloadID,
            isAlerting: extracted.isAlerting,
            isChatty: extracted.isChatty,
            archivedFamily: 1,
            leftStateCount: 24,
            leftSize: CGSize(width: 370, height: 152),
            leftCornerRadius: 23.5,
            leftContainsPrivacy: false,
            leftBackgroundTintRGBA: nil,
            hasDynamicIsland: true,
            rightPermutationsCount: 12,
            jindoSizes: [
                .dynamicIslandExpanded: CGSize(width: 370, height: 148),
                .dynamicIslandCompactLeading: CGSize(width: 64, height: 36.6667),
                .dynamicIslandCompactTrailing: CGSize(width: 56, height: 36.6667),
                .dynamicIslandMinimal: CGSize(width: 36, height: 36.6667),
            ],
            jindoCornerRadii: extracted.surfaceCornerRadii,
            jindoContainsPrivacy: [:],
            jindoWidgetURL: "chronoarchive://open?widgetId=now-playing",
            jindoKeyColorRGBA: [0.06, 0.72, 0.50, 1.0]
        )

        let splicedObj = try #require(try JSONSerialization.jsonObject(with: spliced) as? [String: Any])
        let splicedLeft = try #require(splicedObj["left"] as? [String: Any])
        // Alternating-array layout and system environment tokens are preserved
        let splicedLeftArray = try #require(splicedLeft["viewEntryMetadataByViewIndex"] as? [Any])
        #expect(splicedLeftArray.count == 48)
        let firstLeftEntry = try #require(splicedLeftArray[1] as? [String: Any])
        #expect(firstLeftEntry["customSystemToken"] as? String == "keep-left-0")
        let splicedLeftEnv = try #require(splicedLeft["environment"] as? [String: Any])
        #expect(splicedLeftEnv["_widgetDisplayProperties"] != nil)

        let splicedRight = try #require(splicedObj["right"] as? [String: Any])
        #expect(splicedRight["widgetURL"] as? String == "chronoarchive://open?widgetId=now-playing")
        let keyColor = try #require((splicedRight["keyColor"] as? [String: Any])?["resolved"] as? [Double])
        #expect(keyColor.count == 4)
    }

    // MARK: - 4. Universal CHSWidget Kind & Template Metadata Extraction

    #if canImport(Darwin)
    @objc(CAKTestWidgetStub)
    private final class TestWidgetStub: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let kind: String
        let family: Int

        init(kind: String, family: Int) {
            self.kind = kind
            self.family = family
        }

        func encode(with coder: NSCoder) {
            coder.encode(kind, forKey: "kind")
            coder.encode(family, forKey: "family")
        }

        required init?(coder: NSCoder) {
            self.kind = coder.decodeObject(of: NSString.self, forKey: "kind") as? String ?? ""
            self.family = coder.decodeInteger(forKey: "family")
        }
    }

    @objc(CAKTestLNActionStub)
    private final class TestLNActionStub: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let identifier: String

        init(identifier: String) {
            self.identifier = identifier
        }

        func encode(with coder: NSCoder) {
            coder.encode(identifier, forKey: "identifier")
        }

        required init?(coder: NSCoder) {
            self.identifier = coder.decodeObject(of: NSString.self, forKey: "identifier") as? String ?? ""
        }
    }

    private static func interactivePressDeck(
        intentIdentifier: String = "IncrementChronoCounterIntent"
    ) -> ChronoDocument {
        let openURL = "chronoarchive://open?widgetId=interactive-press"
        func button(
            _ label: String, x: Double, y: Double, link: String? = nil, scale: Double? = 0.98, small: Bool = false
        ) -> ChronoNode {
            .linkButton(.init(
                x: x, y: y, width: small ? 134 : 153, height: 63, label: label,
                url: link.map { "\(openURL)&button=\($0)" } ?? "chronoarchive://mutate?widgetId=interactive-press&key=count&delta=1",
                pressScale: scale, appIntent: link == nil ? intentIdentifier : nil
            ))
        }
        return ChronoDocument(id: "interactive-press", title: "Interactive Press", variables: ["count": 0]) {
            ChronoTimelineEntry(
                medium: {
                    button("Static Link", x: 12, y: 12, link: "static", scale: nil)
                    button("Link 98%", x: 173, y: 12, link: "link98")
                    button("Intent 98% · {{count}}", x: 12, y: 83)
                    button("Link 90%", x: 173, y: 83, link: "link90", scale: 0.90)
                },
                small: {
                    button("Link 98%", x: 12, y: 12, link: "link98", small: true)
                    button("Intent · {{count}}", x: 12, y: 83, small: true)
                }
            )
        }
    }

    @Test("Intent matching preserves declaration order, enabled state and modifier fields")
    func templateAppIntentExtractionAndInteractiveDeckCompilation() throws {
        let writer = ChronoArchiveWriter()
        let frame = CGRect(x: 0, y: 0, width: 1, height: 1)
        let identifier = "org.example.IncrementChronoCounterIntent"
        let action = try NSKeyedArchiver.archivedData(
            withRootObject: TestLNActionStub(identifier: identifier), requiringSecureCoding: true
        )
        func addState(_ modifier: [String: Any], identity: UInt32) throws -> Int {
            let plist = try PropertyListSerialization.data(
                fromPropertyList: [["identity": ["value": identity], "size": [1, 1], "modifier": modifier]],
                format: .binary, options: 0
            )
            let item = DisplayListArchiveBuilder.encodeArchivableModifierItem(
                factoryID: ChronoTemplateExtractor.archivableButtonAppIntentFactoryID,
                bplistAttachmentIndex: writer.addAttachment(plist), childItems: [], frame: frame, identity: identity
            )
            return writer.addAttachment(DisplayListArchiveBuilder.encodeState(size: frame.size, rootItems: [item]))
        }
        let disabled = try addState(["action": ["lnAction": action], "isEnabled": false], identity: 1)
        let other = try addState(["token": "other"], identity: 2)
        let enabled = try addState(["action": ["lnAction": action], "isEnabled": true, "token": "kept"], identity: 3)
        let duplicate = try addState(["token": "other"], identity: 4)
        let auxiliary = try PropertyListSerialization.data(fromPropertyList: ["archiveVersion": 1], format: .binary, options: 0)
        let metadata = ChronoArchiveMetadata(
            stateAttachments: [other, disabled, enabled, duplicate, other], dataAttachment: writer.addAttachment(auxiliary)
        )
        writer.addAttachment(try JSONEncoder().encode(metadata), deduplicate: false)
        let template = try #require(ChronoTemplateExtractor.extract(from: writer.finalize()))
        #expect(template.appIntents.map(\.identifier) == [nil, identifier, identifier])

        let document = Self.interactivePressDeck()
        let report = try ChronoArchiveCompiler.compile(document: document, request: .matching(template: template))
        #expect(report.interactiveHotspotCount == 4)
        #expect(report.unmatchedAppIntentCount == 0)
        let compiled = ChronoTemplateExtractor.extractAppIntents(from: report.archiveData)
        #expect(compiled.map(\.identifier) == [identifier])
        let plist = try #require(compiled.first?.factoryPlist)
        let factories = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [[String: Any]]
        #expect(factories?.first?["size"] as? [Double] == [153, 63])
        let modifier = try #require(factories?.first?["modifier"] as? [String: Any])
        #expect(modifier["isEnabled"] as? Bool == true)
        #expect(modifier["token"] as? String == "kept")

        let unknown = Self.interactivePressDeck(intentIdentifier: "Unknown")
        let fallback = try ChronoArchiveCompiler.compile(document: unknown, request: .init(
            targetSize: ChronoWidgetFamily.systemSmall.defaultPointSize, templateAppIntents: template.appIntents
        ))
        #expect(fallback.interactiveHotspotCount == 2)
        #expect(fallback.unmatchedAppIntentCount == 1)
        #expect(ChronoTemplateExtractor.extractAppIntents(from: fallback.archiveData).isEmpty)

        // Only a type name selects an intent, so malformed JSON can't trigger an arbitrary one.
        for name in ["", "*", "0", "ChronoCounterIntent"] {
            let report = try ChronoArchiveCompiler.compile(
                document: Self.interactivePressDeck(intentIdentifier: name),
                request: .matching(template: template)
            )
            #expect(report.unmatchedAppIntentCount == 1)
        }
    }

    @Test("Only meaningful scales create a pressed state")
    func pressScaleValidation() {
        var button = ChronoNode.LinkButtonNode(x: 0, y: 0, width: 100, label: "Press", url: "app://tap")
        for scale in [0, -0.5, 1, Double.nan, .infinity] {
            button.pressScale = scale
            #expect(button.effectivePressScale == nil)
        }
    }

    @Test("Press feedback preserves layer order and hit bounds")
    func previewButtonPress() throws {
        let button = ChronoNode.linkButton(.init(
            x: 10, y: 10, width: 100, height: 40, label: "Press", url: "app://tap", pressScale: 0.8
        ))
        let footer = ChronoNode.text(.init(text: "Footer", x: 200, y: 140))
        let overlay = ChronoNode.effectGroup(
            x: 150, y: 10, width: 100, height: 40, offsetAnimation: .init(fromX: -140, toX: -140)
        ) {
            ChronoNode.roundedRect(.init(x: 0, y: 0, width: 100, height: 40, cornerRadius: 0, fill: "#FFFFFF"))
        }
        for sibling in [footer, overlay] {
            let document = ChronoDocument(id: "preview", title: "Preview") {
                button
                sibling
            }
            func render(pressed: Bool) throws -> Data {
                let preview = ChronoVectorRenderer.renderCompositePreview(
                    document: document, canvasSize: CGSize(width: 338, height: 158), isDark: false,
                    previewTime: 0, pressedHotspotIndex: pressed ? 0 : nil
                )
                #expect(preview.hotspots.first?.frame == CGRect(x: 10, y: 10, width: 100, height: 40))
                return try #require(preview.image?.dataProvider?.data as Data?)
            }
            let normal = try render(pressed: false)
            let pressed = try render(pressed: true)
            #expect((normal == pressed) == (sibling == overlay))
        }
    }

    @Test("Buttons inside optically filtered groups keep their canvas position", arguments: [0.0, 6.0])
    func hotspotsInsideFilteredGroups(blurRadius: Double) {
        let document = ChronoDocument(title: "Filtered") {
            ChronoNode.effectGroup(x: 100, y: 20, width: 160, height: 100, clipCornerRadius: 12, blurRadius: blurRadius) {
                ChronoNode.linkButton(.init(x: 10, y: 30, width: 80, height: 40, label: "Tap", url: "app://tap"))
            }
        }
        let frame = ChronoVectorRenderer.renderCompositePreview(document: document, isDark: false).hotspots.first?.frame
        #expect(abs((frame?.minX ?? 0) - 110) < 0.01)
        #expect(abs((frame?.minY ?? 0) - 50) < 0.01)
        #expect(abs((frame?.width ?? 0) - 80) < 0.01)
    }

    @Test("ChronoTemplateExtractor recovers arbitrary CHSWidget kind from NSKeyedArchiver auxiliary plist")
    func universalKeyedArchiverWidgetKindExtraction() throws {
        let stub = TestWidgetStub(kind: "com.acme.weather.radar-slot", family: ChronoWidgetFamily.systemLarge.rawValue)
        let keyedWidgetData = try NSKeyedArchiver.archivedData(withRootObject: stub, requiringSecureCoding: false)

        let auxDict: [String: Any] = [
            "archiveVersion": 1,
            "widget": keyedWidgetData,
            "environment": [
                "colorScheme": ["light", "dark"],
                "widgetRenderScheme": [
                    ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                    ["backgroundViewPolicy": 1, "renderingMode": ["mode": 2]],
                ],
            ],
        ]
        let auxPlist = try PropertyListSerialization.data(fromPropertyList: auxDict, format: .binary, options: 0)

        #expect(ChronoTemplateExtractor.extractWidgetKind(from: auxPlist) == "com.acme.weather.radar-slot")
        #expect(ChronoTemplateExtractor.extractWidgetFamily(from: auxPlist) == .systemLarge)

        let perms = try ChronoTemplateExtractor.resolveEnvironmentPermutations(templateAuxiliaryPlist: auxPlist)
        #expect(perms == [
            ChronoEnvironmentPermutation(isDark: false, drawsBackground: true),
            ChronoEnvironmentPermutation(isDark: false, drawsBackground: false),
            ChronoEnvironmentPermutation(isDark: true, drawsBackground: true),
            ChronoEnvironmentPermutation(isDark: true, drawsBackground: false),
        ])
    }

    // MARK: - 4. End-to-End Samples, Swift DSL, JSON Round-Trip & Live Frame Motion

    @Test("Samples compile valid archives across Small, Medium, and Large sizes")
    func compileAllSamples() throws {
        let samples = ChronoSample.all()
        #expect(Set(samples.map(\.id)).count == samples.count)

        let sizes: [CGSize] = [
            ChronoWidgetFamily.systemSmall.defaultPointSize,
            ChronoWidgetFamily.systemMedium.defaultPointSize,
            ChronoWidgetFamily.systemLarge.defaultPointSize,
        ]

        for sample in samples {

            // Verify JSON Codable round-trip
            let json = try JSONEncoder().encode(sample.document)
            let decoded = try JSONDecoder().decode(ChronoDocument.self, from: json)
            #expect(decoded == sample.document)

            for size in sizes {
                let request = ChronoArchiveCompiler.CompileRequest(
                    targetSize: size,
                    widgetKind: "org.openswiftuiproject.openswiftui.chronoarchivekit.test"
                )
                let report = try ChronoArchiveCompiler.compile(document: sample.document, request: request)
                #expect(report.stateCount == 2)
                #expect(report.archiveData.count < 1_500_000)

                let reader = try ChronoArchiveReader(data: report.archiveData)
                let meta = try reader.decodeMetadata()
                #expect(meta.stateAttachments.count == 2)

                let firstState = try reader.attachmentData(at: meta.stateAttachments[0])
                let decodedSize = try #require(ChronoProtobufReader.decodeStateSize(from: firstState))
                #expect(abs(decodedSize.width - size.width) < 0.01)
                #expect(abs(decodedSize.height - size.height) < 0.01)

                // Verify round-trip extraction via ChronoTemplateExtractor
                let extracted = try #require(ChronoTemplateExtractor.extract(from: report.archiveData))
                #expect(extracted.widgetKind == "org.openswiftuiproject.openswiftui.chronoarchivekit.test")
                #expect(abs(extracted.size.width - size.width) < 0.01)
            }
        }
    }

    @Test("Animated preview renderer evaluates distinct frames across timestamps")
    func animatedPreviewProducesDistinctFrames() throws {
        let document = ChronoSample.nowPlaying().document
        let frame0 = ChronoVectorRenderer.renderCompositePreview(
            document: document,
            family: .systemMedium,
            isDark: true,
            previewTime: 0.1
        )
        let frame1 = ChronoVectorRenderer.renderCompositePreview(
            document: document,
            family: .systemMedium,
            isDark: true,
            previewTime: 1.05
        )

        let img0 = try #require(frame0.image)
        let img1 = try #require(frame1.image)
        #expect(img0.width == 1014)
        #expect(img0.height == 474)
        #expect(frame0.hotspots.count == 1)

        let bytes0 = try #require(img0.dataProvider?.data as Data?)
        let bytes1 = try #require(img1.dataProvider?.data as Data?)
        #expect(bytes0 != bytes1)
    }

    @Test("Preview applies alpha-threshold tint instead of drawing the raw white shapes")
    func previewAppliesOpticalFilters() throws {
        let document = ChronoDocument(title: "Threshold", background: ChronoGradient(colors: ["#000000", "#000000"])) {
            ChronoNode.effectGroup(
                x: 0, y: 0, width: 338, height: 158,
                blurRadius: 4,
                alphaThreshold: .init(threshold: 0.5, color: "#FF0000")
            ) {
                ChronoNode.circle(.init(cx: 169, cy: 79, radius: 40, fill: "#FFFFFF"))
            }
        }
        let image = try #require(ChronoVectorRenderer.renderCompositePreview(document: document, isDark: false).image)
        let data = try #require(image.dataProvider?.data as Data?)
        func pixel(x: Int, y: Int) -> [UInt8] {
            let offset = y * image.bytesPerRow + x * 4
            return Array(data[offset..<offset + 3])
        }
        #expect(pixel(x: 507, y: 237) == [255, 0, 0])
        #expect(pixel(x: 30, y: 30) == [0, 0, 0])
    }

    @Test("Opaque and dithered blur compile through ChronoArchiveCompiler, round-trip JSON, and stay inside bounds in previews")
    func opaqueBlurCompileCodableAndPreview() throws {
        func messages(_ data: Data, _ tags: UInt64...) -> [Data] {
            tags.reduce([data]) { current, tag in
                current.flatMap { message in
                    (ChronoProtobufReader.decodeFields(from: message) ?? []).compactMap { field -> Data? in
                        guard field.tag == tag, case .lengthDelimited(let bytes) = field.value else { return nil }
                        return bytes
                    }
                }
            }
        }

        // Compiling opaque + dithered blur options propagates Field 2 and Field 3 into archived DisplayList payloads.
        let compiledDoc = ChronoDocument(
            title: "OpaqueBlur",
            defaultURL: "",
            background: ChronoGradient(colors: ["#000000", "#000000"])
        ) {
            ChronoNode.backdropGlass(.init(x: 10, y: 10, width: 100, height: 60, blurRadius: 12, blurIsOpaque: true, blurDither: true))
            ChronoNode.backdropGlass(.init(x: 120, y: 10, width: 100, height: 60, blurRadius: 12, blurIsOpaque: false, blurDither: false))
            ChronoNode.effectGroup(
                x: 40, y: 20, width: 120, height: 60,
                blurRadius: 10, blurIsOpaque: true, blurDither: true,
                variableBlur: .init(radius: 10, direction: .topToBottom, isOpaque: true, dither: true)
            ) {
                ChronoNode.roundedRect(.init(x: 0, y: 0, width: 120, height: 60, cornerRadius: 0, fill: "#FF0000"))
            }
        }
        let encodedJSON = try JSONEncoder().encode(compiledDoc)
        let decodedDoc = try JSONDecoder().decode(ChronoDocument.self, from: encodedJSON)
        #expect(decodedDoc == compiledDoc)

        let report = try ChronoArchiveCompiler.compile(document: compiledDoc)
        let reader = try ChronoArchiveReader(data: report.archiveData)
        let meta = try reader.decodeMetadata()
        let stateBytes = try reader.attachmentData(at: meta.stateAttachments[0])
        let rootItems = messages(stateBytes, 2, 1)
        // Find backdrop items (wrapped in outer mask Effect Tag 6) and check BlurStyle Fields 2 & 3.
        let backdropBlurs = rootItems.flatMap { messages($0, 2, 2, 1, 1, 1, 11, 3, 1) }
        try #require(backdropBlurs.count == 2)
        let firstBackdropFields = try #require(ChronoProtobufReader.decodeFields(from: backdropBlurs[0]))
        let secondBackdropFields = try #require(ChronoProtobufReader.decodeFields(from: backdropBlurs[1]))
        #expect(firstBackdropFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(firstBackdropFields.first(where: { $0.tag == 3 })?.value == .varint(1))
        #expect(secondBackdropFields.first(where: { $0.tag == 2 }) == nil)
        #expect(secondBackdropFields.first(where: { $0.tag == 3 }) == nil)

        // Find variableBlur (outer) and blur (inner) on the effectGroup and check Fields 2 & 3.
        let varBlurMsgs = rootItems.flatMap { messages($0, 2, 1, 9, 18) }
        let innerBlurMsgs = rootItems.flatMap { messages($0, 2, 2, 1, 2, 1, 9, 1) }
        try #require(varBlurMsgs.count == 1)
        try #require(innerBlurMsgs.count == 1)
        let varBlurFields = try #require(ChronoProtobufReader.decodeFields(from: varBlurMsgs[0]))
        let innerBlurFields = try #require(ChronoProtobufReader.decodeFields(from: innerBlurMsgs[0]))
        #expect(varBlurFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(varBlurFields.first(where: { $0.tag == 3 })?.value == .varint(1))
        #expect(innerBlurFields.first(where: { $0.tag == 2 })?.value == .varint(1))
        #expect(innerBlurFields.first(where: { $0.tag == 3 })?.value == .varint(1))

        // Preview optics: opaque blur stays inside group bounds with solid inner edge; soft blur bleeds outside.
        func renderRedBox(opaque: Bool) throws -> CGImage {
            let doc = ChronoDocument(title: "PreviewBlur", background: ChronoGradient(colors: ["#000000", "#000000"])) {
                ChronoNode.effectGroup(x: 40, y: 20, width: 120, height: 60, blurRadius: 10, blurIsOpaque: opaque) {
                    ChronoNode.roundedRect(.init(x: 0, y: 0, width: 120, height: 60, cornerRadius: 0, fill: "#FF0000"))
                }
            }
            return try #require(ChronoVectorRenderer.renderCompositePreview(document: doc, isDark: false).image)
        }
        func redChannel(in image: CGImage, ptX: Int, ptY: Int) throws -> UInt8 {
            let scale = Int(ChronoVectorRenderer.renderScale)
            let data = try #require(image.dataProvider?.data as Data?)
            return data[(ptY * scale) * image.bytesPerRow + (ptX * scale) * 4]
        }

        let opaquePreview = try renderRedBox(opaque: true)
        let softPreview = try renderRedBox(opaque: false)
        // Outside left edge (x = 34pt) vs just inside left edge (x = 41pt)
        #expect(try redChannel(in: opaquePreview, ptX: 34, ptY: 50) == 0)
        #expect(try redChannel(in: opaquePreview, ptX: 41, ptY: 50) == 255)
        #expect(try redChannel(in: softPreview, ptX: 34, ptY: 50) > 20)
        #expect(try redChannel(in: softPreview, ptX: 41, ptY: 50) < 220)
    }

    @Test("Variable actions round-trip through their URL and only change the targeted document")
    func variableActionRoundTrip() throws {
        let action = ChronoVariableAction(documentID: "water & tea", key: "ml", delta: -250)
        let url = try #require(URL(string: action.urlString(scheme: "myapp")))
        #expect(url.scheme == "myapp")
        #expect(ChronoVariableAction(url: url) == action)

        var target = ChronoDocument(id: "water & tea", title: "", variables: ["ml": 1000], entries: [])
        var other = ChronoDocument(id: "other", title: "", variables: ["ml": 1000], entries: [])
        #expect(action.apply(to: &target))
        #expect(!action.apply(to: &other))
        #expect(target.variables["ml"] == 750)
        #expect(other.variables["ml"] == 1000)

        #expect(ChronoVariableAction(url: URL(string: "myapp://open?key=ml")!) == nil)
        #expect(ChronoVariableAction(url: URL(string: "myapp://mutate?delta=1")!) == nil)
    }

    @Test("ChronoArchiveExtensionRuntime stays uninstalled until explicitly invoked")
    func optInExtensionRuntimeBehavior() {
        #expect(!ChronoArchiveExtensionRuntime.isInstalled)
        #expect(!ChronoArchiveExtensionRuntime.hasActiveProvider)
        #expect(!ChronoArchiveExtensionRuntime.isLiveActivityInstalled)
        #expect(!ChronoArchiveExtensionRuntime.hasActiveLiveActivityProvider)

        let attached = ChronoArchiveExtensionRuntime.installDocumentProvider { _ in nil }
        #expect(attached == ChronoArchiveExtensionRuntime.isInstalled)
        #expect(ChronoArchiveExtensionRuntime.hasActiveProvider)

        let activityAttached = ChronoArchiveExtensionRuntime.installLiveActivityProvider { _ in nil }
        #expect(activityAttached == ChronoArchiveExtensionRuntime.isLiveActivityInstalled)
        #expect(ChronoArchiveExtensionRuntime.hasActiveLiveActivityProvider)

        ChronoArchiveExtensionRuntime.uninstall()
        ChronoArchiveExtensionRuntime.uninstallLiveActivityProvider()
        #expect(!ChronoArchiveExtensionRuntime.hasActiveProvider)
        #expect(!ChronoArchiveExtensionRuntime.hasActiveLiveActivityProvider)
    }

    @Test("Live Activity compiler deduplicates 72 state slots, retargets seeded AppIntents, and handles auto-derived fallback layouts")
    func compileLiveActivityEndToEndAndIntentRetargeting() throws {
        // 1. Build a 72-state template .activity-archive carrying a seeded AddPushUpsIntent
        let templateWriter = ChronoArchiveWriter()
        let intentID = "ChronoArchiveKitExample.AddPushUpsIntent"
        let lnActionData = try NSKeyedArchiver.archivedData(
            withRootObject: TestLNActionStub(identifier: intentID),
            requiringSecureCoding: true
        )
        let seedPlist = try PropertyListSerialization.data(
            fromPropertyList: [[
                "identity": ["value": UInt32(7)],
                "size": [100.0, 34.0],
                "modifier": [
                    "action": ["lnAction": lnActionData],
                    "isEnabled": true,
                ],
            ]],
            format: .binary,
            options: 0
        )
        let seedItem = DisplayListArchiveBuilder.encodeArchivableModifierItem(
            factoryID: ChronoTemplateExtractor.archivableButtonAppIntentFactoryID,
            bplistAttachmentIndex: templateWriter.addAttachment(seedPlist),
            childItems: [],
            frame: CGRect(x: 0, y: 0, width: 100, height: 34),
            identity: 7
        )
        let bannerSeedState = templateWriter.addAttachment(
            DisplayListArchiveBuilder.encodeState(size: CGSize(width: 374, height: 144), rootItems: [seedItem])
        )
        let emptyIslandState = templateWriter.addAttachment(
            DisplayListArchiveBuilder.encodeState(size: CGSize(width: 374, height: 148), rootItems: [])
        )

        var leftPerms: [ChronoLiveActivityEnvironmentPermutation] = []
        for dark in [false, true] {
            for lum in [true, false] {
                for redact in [0, 2, 1] {
                    for bg in [true, false] {
                        leftPerms.append(.init(
                            isDark: dark,
                            isLuminanceReduced: lum,
                            redactionReasons: redact,
                            drawsBackground: bg
                        ))
                    }
                }
            }
        }
        let rightPerms = leftPerms.filter(\.isDark)
        #expect(leftPerms.count == 24)
        #expect(rightPerms.count == 12)

        let auxJSON = try ChronoLiveActivityTemplateExtractor.buildCompositeMetadataJSON(
            templateAuxiliaryJSON: nil,
            activityID: "11111111-2222-3333-4444-555555555555",
            payloadID: "ChronoPublishedActivity",
            isAlerting: false,
            isChatty: false,
            archivedFamily: 1,
            leftStateCount: 24,
            leftSize: CGSize(width: 374, height: 144),
            leftCornerRadius: 23.5,
            leftContainsPrivacy: false,
            leftBackgroundTintRGBA: nil,
            hasDynamicIsland: true,
            rightPermutationsCount: 12,
            jindoSizes: [:],
            jindoCornerRadii: [:],
            jindoContainsPrivacy: [:],
            jindoWidgetURL: nil,
            jindoKeyColorRGBA: nil
        )
        // Patch environment axes on auxJSON so extraction sees all 24 / 12 permutations
        var rootObj = try #require(try JSONSerialization.jsonObject(with: auxJSON) as? [String: Any])
        var leftObj = try #require(rootObj["left"] as? [String: Any])
        leftObj["environment"] = [
            "colorScheme": ["light", "dark"],
            "isLuminanceReduced": [["rawValue": true], ["rawValue": false]],
            "redactionReasons": [0, 2, 1],
            "widgetRenderScheme": [
                ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                ["backgroundViewPolicy": 1, "renderingMode": ["mode": 2]],
            ],
        ]
        rootObj["left"] = leftObj
        var rightObj = try #require(rootObj["right"] as? [String: Any])
        rightObj["environment"] = [
            "colorScheme": ["dark"],
            "isLuminanceReduced": [["rawValue": true], ["rawValue": false]],
            "redactionReasons": [0, 2, 1],
            "widgetRenderScheme": [
                ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                ["backgroundViewPolicy": 1, "renderingMode": ["mode": 2]],
            ],
        ]
        rootObj["right"] = rightObj
        let fullAuxIdx = templateWriter.addAttachment(
            try JSONSerialization.data(withJSONObject: rootObj, options: [.sortedKeys]),
            deduplicate: false
        )
        let templateStates = Array(repeating: bannerSeedState, count: 24) + Array(repeating: emptyIslandState, count: 48)
        _ = templateWriter.addAttachment(
            try JSONEncoder().encode(ChronoArchiveMetadata(stateAttachments: templateStates, dataAttachment: fullAuxIdx)),
            deduplicate: false
        )
        let templateArchive = templateWriter.finalize()
        let template = try #require(ChronoLiveActivityTemplateExtractor.extract(from: templateArchive))
        #expect(template.leftPermutations.count == 24)
        #expect(template.rightPermutations.count == 12)
        #expect(template.appIntents.map(\.identifier) == [intentID])

        // 2. Compile Now Playing (60fps spinning vinyl + pulsing EQ bars) across all 72 states
        let nowPlaying = ChronoSample.nowPlaying().document
        let nowReport = try ChronoArchiveCompiler.compileLiveActivity(
            document: nowPlaying,
            request: .matching(template: template, document: nowPlaying)
        )
        #expect(nowReport.stateCount == 72)
        #expect(ChronoArchiveReader.isValidArchive(nowReport.archiveData))
        #expect(ChronoLiveActivityTemplateExtractor.isLiveActivityArchive(nowReport.archiveData))

        let nowReader = try ChronoArchiveReader(data: nowReport.archiveData)
        let nowMeta = try nowReader.decodeMetadata()
        #expect(nowMeta.stateAttachments.count == 72)
        // 24 left + 48 right states deduplicate to at most 12 unique state attachments!
        #expect(Set(nowMeta.stateAttachments).count <= 12)

        // 3. Compile Push-Ups and confirm AddPushUpsIntent retargets across Lock Screen & Expanded Island
        let pushUps = ChronoSample.pushUps(appIntent: "AddPushUpsIntent").document
        let pushReport = try ChronoArchiveCompiler.compileLiveActivity(
            document: pushUps,
            request: .matching(template: template, document: pushUps)
        )
        #expect(pushReport.stateCount == 72)
        #expect(pushReport.interactiveHotspotCount >= 1)
        #expect(pushReport.unmatchedAppIntentCount == 0)
        let retargetedIntents = ChronoTemplateExtractor.extractAppIntents(from: pushReport.archiveData)
        #expect(retargetedIntents.contains(where: { $0.identifier == intentID }))

        // 4. Fallback layout synthesis for any document without explicit `liveActivity`
        let fallbackDoc = ChronoSample.hydration().document
        #expect(fallbackDoc.liveActivity == nil)
        let fallbackReport = try ChronoArchiveCompiler.compileLiveActivity(document: fallbackDoc)
        #expect(fallbackReport.stateCount == 6)
        #expect(ChronoLiveActivityTemplateExtractor.isLiveActivityArchive(fallbackReport.archiveData))

        // 5. Resilient JSON aliases (`lockScreen`, `supplementalSmall`, `designWidth`, non-uniform `scaleAnimation`)
        let aliasJSON = Data(#"""
        {
          "id": "alias-test",
          "title": "Alias Test",
          "nodes": [],
          "liveActivity": {
            "keyColor": "#10B981",
            "lockScreen": {
              "designWidth": 374,
              "designHeight": 150,
              "nodes": [
                {
                  "type": "effectGroup",
                  "x": 10, "y": 10, "width": 6, "height": 20,
                  "scaleAnimation": { "fromScaleX": 1.0, "fromScaleY": 0.35, "toScaleX": 1.0, "toScaleY": 1.0, "duration": 0.6 },
                  "children": []
                }
              ]
            },
            "supplementalSmall": { "width": 158, "height": 74, "nodes": [] }
          }
        }
        """#.utf8)
        let decodedAlias = try JSONDecoder().decode(ChronoDocument.self, from: aliasJSON)
        #expect(decodedAlias.liveActivity?.banner?.height == 150)
        #expect(decodedAlias.liveActivity?.small?.width == 158)
        #expect(ChronoVectorRenderer.hasAnimatedEffects(decodedAlias))
    }

    @Test("Live Activity vector preview animates across timestamps for Lock Screen and Dynamic Island surfaces")
    func liveActivityAnimatedPreviewProducesDistinctFrames() throws {
        let document = ChronoSample.nowPlaying().document
        let frame0 = ChronoVectorRenderer.renderLiveActivityPreview(
            document: document,
            surface: .dynamicIslandExpanded,
            isDark: true,
            previewTime: 0.05
        )
        let frame1 = ChronoVectorRenderer.renderLiveActivityPreview(
            document: document,
            surface: .dynamicIslandExpanded,
            isDark: true,
            previewTime: 0.50
        )
        let img0 = try #require(frame0.image)
        let img1 = try #require(frame1.image)
        #expect(frame0.hotspots.count == 1)
        let bytes0 = try #require(img0.dataProvider?.data as Data?)
        let bytes1 = try #require(img1.dataProvider?.data as Data?)
        #expect(bytes0 != bytes1)

        for surface in [
            ChronoLiveActivitySurface.lockScreenBanner,
            .dynamicIslandCompactLeading,
            .dynamicIslandCompactTrailing,
            .dynamicIslandMinimal,
        ] {
            let preview = ChronoVectorRenderer.renderLiveActivityPreview(
                document: document,
                surface: surface,
                isDark: true,
                previewTime: 0.2
            )
            #expect(preview.image != nil)
        }
    }
    #endif
}
