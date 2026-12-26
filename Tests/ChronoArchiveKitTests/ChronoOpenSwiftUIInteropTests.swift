import ChronoArchiveCore
#if canImport(Darwin)
import ChronoArchiveKit
import ChronoArchiveSamples
import CoreGraphics
#endif
import Foundation
import Testing

@Suite("ChronoArchiveKit + OpenSwiftUI Interop Suite")
struct ChronoOpenSwiftUIInteropTests {
    @Test("Factory normalizer rewrites SwiftUI and WidgetKit factory identifiers without altering attachment count")
    func factoryNormalizerRewritesIdentifiersLosslessly() throws {
        let writer = ChronoArchiveWriter()
        let rect = CGRect(x: 0, y: 0, width: 338, height: 158)
        let linkPlist = try ChronoTemplateExtractor.encodeArchivableLinkModifierPlist(
            url: URL(string: "chronoarchive://tap")!,
            identity: 101,
            size: CGSize(width: 120, height: 30)
        )
        let linkPlistIdx = writer.addAttachment(linkPlist)
        let urlPlist = try ChronoTemplateExtractor.encodeWidgetURLModifierPlist(
            url: URL(string: "chronoarchive://open")!,
            identity: 102,
            size: rect.size
        )
        let urlPlistIdx = writer.addAttachment(urlPlist)

        let fill = DisplayListArchiveBuilder.encodeColorFillItem(
            color: ChronoRGBA(hex: "#38BDF8"),
            frame: CGRect(x: 16, y: 114, width: 120, height: 30),
            identity: 100
        )
        let linkHotspot = DisplayListArchiveBuilder.encodeArchivableModifierItem(
            factoryID: "SwiftUI.ArchivableLinkModifier",
            bplistAttachmentIndex: linkPlistIdx,
            childItems: [fill],
            frame: CGRect(x: 16, y: 114, width: 120, height: 30),
            identity: 101
        )
        let states = DisplayListArchiveBuilder.encodeInteractivePressStatesItem(
            normalItems: [linkHotspot], pressedItems: [linkHotspot], frame: rect, identity: 103
        )
        let rootURL = DisplayListArchiveBuilder.encodeArchivableModifierItem(
            factoryID: "WidgetKit.WidgetURLModifier",
            bplistAttachmentIndex: urlPlistIdx,
            childItems: [states],
            frame: rect,
            identity: 102
        )
        let stateIdx = writer.addAttachment(DisplayListArchiveBuilder.encodeState(size: rect.size, rootItems: [rootURL]))
        let metaBytes = try JSONEncoder().encode(ChronoArchiveMetadata(stateAttachments: [stateIdx]))
        _ = writer.addAttachment(metaBytes, deduplicate: false)
        let archiveData = writer.finalize()

        let originalReader = try ChronoArchiveReader(data: archiveData)

        var seenIDs: Set<String> = []
        let rewritten = try ChronoArchiveFactoryNormalizer.rewriteFactoryIdentifiers(in: archiveData) { rawID, _ in
            seenIDs.insert(rawID)
            if rawID == "SwiftUI.ArchivableLinkModifier" {
                return "OpenSwiftUI.ArchivableLinkModifier"
            }
            if rawID == "WidgetKit.WidgetURLModifier" {
                return "ChronoCompat.WidgetURLModifier"
            }
            return rawID
        }

        #expect(seenIDs.contains("SwiftUI.ArchivableLinkModifier"))
        #expect(seenIDs.contains("WidgetKit.WidgetURLModifier"))

        let rewrittenReader = try ChronoArchiveReader(data: rewritten)
        #expect(rewrittenReader.entries.count == originalReader.entries.count)

        let meta = try rewrittenReader.decodeMetadata()
        let firstState = try rewrittenReader.attachmentData(at: meta.stateAttachments[0])
        let stateASCII = String(decoding: firstState, as: UTF8.self)
        #expect(stateASCII.contains("OpenSwiftUI.ArchivableLinkModifier"))
        #expect(stateASCII.contains("ChronoCompat.WidgetURLModifier"))
        #expect(!stateASCII.contains("\u{1E}SwiftUI.ArchivableLinkModifier"))
        #expect(!stateASCII.contains("WidgetKit.WidgetURLModifier"))
        #expect(stateASCII.components(separatedBy: "OpenSwiftUI.ArchivableLinkModifier").count - 1 == 2)
    }

    #if CHRONOARCHIVEKIT_OPENSWIFTUI && canImport(OpenSwiftUI)
    @Test("Sample archives decode and render through OpenSwiftUI._ArchivedViewStates (#1334)")
    @MainActor
    func samplesDecodeAndRenderThroughOpenSwiftUI() throws {
        guard #available(iOS 18.0, macOS 15.0, visionOS 2.0, *) else { return }

        for sample in ChronoSample.all() {
            let report = try ChronoArchiveCompiler.compile(
                document: sample.document,
                request: .init(targetSize: CGSize(width: 338, height: 158), family: .systemMedium)
            )

            let diagnostics = try ChronoOpenSwiftUIPlayer.inspectStates(in: report.archiveData)
            #expect(diagnostics.count == 2)
            #expect(diagnostics[0].containsInteractiveControls == (report.interactiveHotspotCount > 0))
            #expect(abs(diagnostics[0].size.width - 338) < 0.01)
            #expect(abs(diagnostics[0].size.height - 158) < 0.01)

            let cgImage = try ChronoOpenSwiftUIPlayer.renderCGImage(
                from: report.archiveData,
                stateIndex: 0,
                isDarkAppearance: true,
                scale: 2.0
            )
            #expect(cgImage.width == 676)
            #expect(cgImage.height == 316)
        }
    }

    @Test("Compiled Live Activity .activity-archive decodes and renders all Lock Screen and Dynamic Island surfaces via OpenSwiftUI")
    @MainActor
    func liveActivityArchivesDecodeAndRenderThroughOpenSwiftUI() throws {
        guard #available(iOS 18.0, macOS 15.0, visionOS 2.0, *) else { return }

        for sample in [ChronoSample.nowPlaying(), ChronoSample.pushUps()] {
            let report = try ChronoArchiveCompiler.compileLiveActivity(document: sample.document)
            #expect(report.stateCount == 6)

            let diagnostics = try ChronoOpenSwiftUIPlayer.inspectStates(in: report.archiveData)
            #expect(diagnostics.count == 6)
            // State 0 & 1: Lock Screen Banner, State 2: Expanded Island (both carry interactive button in Now Playing & Push-Ups)
            #expect(diagnostics[0].containsInteractiveControls)
            #expect(diagnostics[2].containsInteractiveControls)

            for stateIndex in 0..<diagnostics.count {
                let expectedSize = diagnostics[stateIndex].size
                let cgImage = try ChronoOpenSwiftUIPlayer.renderCGImage(
                    from: report.archiveData,
                    stateIndex: stateIndex,
                    isDarkAppearance: true,
                    scale: 2.0
                )
                #expect(abs(Double(cgImage.width) - Double(expectedSize.width * 2.0)) <= 2.0)
                #expect(abs(Double(cgImage.height) - Double(expectedSize.height * 2.0)) <= 2.0)
            }
        }
    }
    #endif
}
