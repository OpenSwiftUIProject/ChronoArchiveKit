import ChronoArchiveCore
#if canImport(Darwin)
import ChronoArchiveExtension
@testable import ChronoArchiveKit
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

    // MARK: - 3. Universal CHSWidget Kind & Template Metadata Extraction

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

        let document = ChronoFXPresets.interactivePressDeck().document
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

        let unknown = ChronoFXPresets.interactivePressDeck(intentIdentifier: "Unknown").document
        let fallback = try ChronoArchiveCompiler.compile(document: unknown, request: .init(
            targetSize: ChronoWidgetFamily.systemSmall.defaultPointSize, templateAppIntents: template.appIntents
        ))
        #expect(fallback.interactiveHotspotCount == 2)
        #expect(fallback.unmatchedAppIntentCount == 1)
        #expect(ChronoTemplateExtractor.extractAppIntents(from: fallback.archiveData).isEmpty)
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

    // MARK: - 4. End-to-End Presets, Swift DSL, JSON Round-Trip & Live Frame Motion

    @Test("All 5 FX showcase presets compile valid archives across Small, Medium, and Large sizes")
    func compileAllShowcasePresets() throws {
        let presets = ChronoFXPresets.allPresets()
        #expect(presets.count == 5)

        let sizes: [CGSize] = [
            ChronoWidgetFamily.systemSmall.defaultPointSize,
            ChronoWidgetFamily.systemMedium.defaultPointSize,
            ChronoWidgetFamily.systemLarge.defaultPointSize,
        ]

        for preset in presets {
            if preset.id != "fx-interactive-press" {
                #expect(ChronoVectorRenderer.hasAnimatedEffects(preset.document))
            }

            // Verify JSON Codable round-trip
            let json = try JSONEncoder().encode(preset.document)
            let decoded = try JSONDecoder().decode(ChronoDocument.self, from: json)
            #expect(decoded == preset.document)

            for size in sizes {
                let request = ChronoArchiveCompiler.CompileRequest(
                    targetSize: size,
                    widgetKind: "org.openswiftuiproject.openswiftui.chronoarchivekit.test"
                )
                let report = try ChronoArchiveCompiler.compile(document: preset.document, request: request)
                #expect(report.stateCount == 2)
                #expect(report.interactiveHotspotCount >= 1)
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
        let vinyl = ChronoFXPresets.vinylSpinAndAura().document
        let frame0 = ChronoVectorRenderer.renderCompositePreview(
            document: vinyl,
            family: .systemMedium,
            isDark: true,
            previewTime: 0.1
        )
        let frame1 = ChronoVectorRenderer.renderCompositePreview(
            document: vinyl,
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

    @Test("ChronoArchiveExtensionRuntime stays uninstalled until explicitly invoked")
    func optInExtensionRuntimeBehavior() {
        #expect(!ChronoArchiveExtensionRuntime.isInstalled)
        #expect(!ChronoArchiveExtensionRuntime.hasActiveProvider)

        let attached = ChronoArchiveExtensionRuntime.installDocumentProvider { _ in nil }
        #expect(attached == ChronoArchiveExtensionRuntime.isInstalled)
        #expect(ChronoArchiveExtensionRuntime.hasActiveProvider)

        ChronoArchiveExtensionRuntime.uninstall()
        #expect(!ChronoArchiveExtensionRuntime.hasActiveProvider)
    }
    #endif
}
