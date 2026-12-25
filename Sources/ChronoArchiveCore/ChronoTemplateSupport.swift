#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

// MARK: - ChronoWidgetFamily

/// Widget presentation family dimensions and raw `CHSWidgetFamily` integer identifiers.
public enum ChronoWidgetFamily: Int, Sendable, Codable, CaseIterable, Equatable {
    case systemSmall = 1
    case systemMedium = 2
    case systemLarge = 3
    case systemExtraLarge = 4
    case accessoryCircular = 5
    case accessoryRectangular = 6
    case accessoryInline = 7

    public var defaultPointSize: CGSize {
        switch self {
        case .systemSmall:
            return CGSize(width: 158, height: 158)
        case .systemMedium:
            return CGSize(width: 338, height: 158)
        case .systemLarge:
            return CGSize(width: 338, height: 354)
        case .systemExtraLarge:
            return CGSize(width: 718, height: 354)
        case .accessoryCircular:
            return CGSize(width: 76, height: 76)
        case .accessoryRectangular:
            return CGSize(width: 172, height: 76)
        case .accessoryInline:
            return CGSize(width: 234, height: 26)
        }
    }

    public static func infer(from size: CGSize) -> ChronoWidgetFamily {
        if size.height < 90 {
            if abs(size.width - size.height) < 12 {
                return .accessoryCircular
            }
            return size.height < 40 ? .accessoryInline : .accessoryRectangular
        }
        if size.width > 500 {
            return .systemExtraLarge
        }
        if size.width < 230 && size.height < 230 {
            return .systemSmall
        }
        if size.height > 230 {
            return .systemLarge
        }
        return .systemMedium
    }
}

// MARK: - ChronoEnvironmentPermutation

/// Resolved host environment variant for an individual `stateAttachments[i]` entry inside a `.chrono-timeline` archive.
public struct ChronoEnvironmentPermutation: Sendable, Hashable, Equatable {
    public var isDark: Bool
    public var drawsBackground: Bool

    public init(isDark: Bool, drawsBackground: Bool = true) {
        self.isDark = isDark
        self.drawsBackground = drawsBackground
    }
}

// MARK: - ChronoExtractedAppIntent & ChronoExtractedTemplate

/// An `ArchivableButtonAppIntentModifier` payload extracted from a template `.chrono-timeline` archive for reuse.
public struct ChronoExtractedAppIntent: Sendable, Equatable {
    public var identifier: String?
    public var factoryID: String
    public var factoryPlist: Data

    public init(
        identifier: String? = nil,
        factoryID: String = ChronoTemplateExtractor.archivableButtonAppIntentFactoryID,
        factoryPlist: Data
    ) {
        self.identifier = identifier
        self.factoryID = factoryID
        self.factoryPlist = factoryPlist
    }

    package var isEnabled: Bool {
        modifier?["isEnabled"] as? Bool ?? true
    }

    fileprivate var modifier: NSDictionary? {
        let factories = try? PropertyListSerialization.propertyList(from: factoryPlist, format: nil) as? [[String: Any]]
        return factories?.first?["modifier"] as? NSDictionary
    }
}

/// Metadata extracted from a system-generated template `.chrono-timeline` archive (such as a `Color.clear` shell widget).
public struct ChronoExtractedTemplate: Sendable {
    public var size: CGSize
    public var family: ChronoWidgetFamily
    public var widgetKind: String?
    public var auxiliaryPlist: Data
    public var environmentPermutations: [ChronoEnvironmentPermutation]
    public var appIntents: [ChronoExtractedAppIntent]
    public var archiveMetadata: ChronoArchiveMetadata?

    public init(
        size: CGSize,
        family: ChronoWidgetFamily,
        widgetKind: String?,
        auxiliaryPlist: Data,
        environmentPermutations: [ChronoEnvironmentPermutation],
        appIntents: [ChronoExtractedAppIntent] = [],
        archiveMetadata: ChronoArchiveMetadata? = nil
    ) {
        self.size = size
        self.family = family
        self.widgetKind = widgetKind
        self.auxiliaryPlist = auxiliaryPlist
        self.environmentPermutations = environmentPermutations
        self.appIntents = appIntents
        self.archiveMetadata = archiveMetadata
    }
}

// MARK: - ChronoTemplateExtractor & Modifier Plist Builders

/// Utilities for inspecting template `.chrono-timeline` archives, splicing `WidgetAuxiliaryMetadata` plists,
/// and encoding binary plists for `SwiftUI.ArchivableLinkModifier` and `WidgetKit.WidgetURLModifier`.
public enum ChronoTemplateExtractor {
    public static let archivableLinkFactoryID = "SwiftUI.ArchivableLinkModifier"
    public static let archivableButtonAppIntentFactoryID = "SwiftUI.ArchivableButtonAppIntentModifier"

    /// Extracts target dimensions, `CHSWidget.kind`, environment permutation order, auxiliary plist,
    /// and any native `ArchivableButtonAppIntentModifier` payloads from an existing `.chrono-timeline` archive.
    public static func extract(from archiveData: Data) -> ChronoExtractedTemplate? {
        guard let reader = try? ChronoArchiveReader(data: archiveData),
              let meta = try? reader.decodeMetadata(),
              let auxIndex = meta.dataAttachment,
              let auxPlist = try? reader.attachmentData(at: auxIndex)
        else {
            return nil
        }

        var detectedSize = extractTargetSizeFromAuxiliary(auxPlist) ?? CGSize(width: 338, height: 158)
        if let firstStateIdx = meta.stateAttachments.first,
           let stateSlice = try? reader.attachmentData(at: firstStateIdx),
           let parsedSize = ChronoProtobufReader.decodeStateSize(from: stateSlice),
           parsedSize.width > 10,
           parsedSize.height > 10 {
            detectedSize = parsedSize
        }

        let detectedKind = extractWidgetKind(from: auxPlist)
        let detectedFamily = extractWidgetFamily(from: auxPlist) ?? ChronoWidgetFamily.infer(from: detectedSize)
        let permutations = (try? resolveEnvironmentPermutations(templateAuxiliaryPlist: auxPlist)) ?? [
            ChronoEnvironmentPermutation(isDark: false, drawsBackground: true),
            ChronoEnvironmentPermutation(isDark: true, drawsBackground: true),
        ]

        return ChronoExtractedTemplate(
            size: detectedSize,
            family: detectedFamily,
            widgetKind: detectedKind,
            auxiliaryPlist: auxPlist,
            environmentPermutations: permutations,
            appIntents: extractAppIntents(from: reader, metadata: meta),
            archiveMetadata: meta
        )
    }

    /// Extracts distinct `ArchivableButtonAppIntentModifier` payloads embedded in `archiveData` in declaration order.
    public static func extractAppIntents(from archiveData: Data) -> [ChronoExtractedAppIntent] {
        guard let reader = try? ChronoArchiveReader(data: archiveData),
              let meta = try? reader.decodeMetadata()
        else {
            return []
        }
        return extractAppIntents(from: reader, metadata: meta)
    }

    /// Universally extracts the `CHSWidget.kind` string from either an unkeyed dictionary or an `NSKeyedArchiver` binary plist.
    public static func extractWidgetKind(from auxiliaryPlist: Data) -> String? {
        guard let root = try? PropertyListSerialization.propertyList(from: auxiliaryPlist, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        if let widgetDict = root["widget"] as? [String: Any],
           let kind = widgetDict["kind"] as? String {
            return kind
        }
        if let widgetData = root["widget"] as? Data,
           let keyed = try? PropertyListSerialization.propertyList(from: widgetData, options: [], format: nil) as? [String: Any],
           let objects = keyed["$objects"] as? [Any] {
            // In NSKeyedArchiver output for CHSWidget, the root dictionary ($top.root -> objects[rootIdx]) stores "kind" -> CFKeyedArchiverUID.
            if let top = keyed["$top"] as? [String: Any],
               let rootRef = top["root"],
               let rootIdx = parseKeyedArchiverUID(rootRef),
               objects.indices.contains(rootIdx),
               let rootObj = objects[rootIdx] as? [String: Any],
               let kindRef = rootObj["kind"],
               let kindIdx = parseKeyedArchiverUID(kindRef),
               objects.indices.contains(kindIdx),
               let exactKind = objects[kindIdx] as? String {
                return exactKind
            }
            // Secondary scan across archived dictionaries inside $objects that carry a "kind" key.
            for obj in objects {
                if let dict = obj as? [String: Any],
                   let kindRef = dict["kind"],
                   let kindIdx = parseKeyedArchiverUID(kindRef),
                   objects.indices.contains(kindIdx),
                   let exactKind = objects[kindIdx] as? String {
                    return exactKind
                }
            }
        }
        return nil
    }

    public static func extractWidgetFamily(from auxiliaryPlist: Data) -> ChronoWidgetFamily? {
        guard let root = try? PropertyListSerialization.propertyList(from: auxiliaryPlist, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        if let widgetDict = root["widget"] as? [String: Any],
           let raw = widgetDict["family"] as? Int,
           let family = ChronoWidgetFamily(rawValue: raw) {
            return family
        }
        if let widgetData = root["widget"] as? Data,
           let keyed = try? PropertyListSerialization.propertyList(from: widgetData, options: [], format: nil) as? [String: Any],
           let objects = keyed["$objects"] as? [Any],
           let top = keyed["$top"] as? [String: Any],
           let rootRef = top["root"],
           let rootIdx = parseKeyedArchiverUID(rootRef),
           objects.indices.contains(rootIdx),
           let rootObj = objects[rootIdx] as? [String: Any],
           let raw = rootObj["family"] as? Int,
           let family = ChronoWidgetFamily(rawValue: raw) {
            return family
        }
        return nil
    }

    /// Resolves the cartesian product of environment permutations expected by `chronod` / `_ArchivedViewHost`
    /// in lexicographical environment key order.
    public static func resolveEnvironmentPermutations(
        templateAuxiliaryPlist: Data?
    ) throws -> [ChronoEnvironmentPermutation] {
        guard let templateAuxiliaryPlist,
              let root = try PropertyListSerialization.propertyList(
                  from: templateAuxiliaryPlist,
                  options: [],
                  format: nil
              ) as? [String: Any],
              let envDict = root["environment"] as? [String: Any]
        else {
            return [
                ChronoEnvironmentPermutation(isDark: false, drawsBackground: true),
                ChronoEnvironmentPermutation(isDark: true, drawsBackground: true),
            ]
        }

        let sortedAxes: [(key: String, values: [Any])] = envDict.keys.sorted().compactMap { key in
            guard let arr = envDict[key] as? [Any], arr.count > 1 else { return nil }
            return (key, arr)
        }

        let totalPermutations = sortedAxes.reduce(1) { $0 * $1.values.count }
        guard totalPermutations > 0 else {
            return [ChronoEnvironmentPermutation(isDark: false, drawsBackground: true)]
        }

        let defaultDark: Bool = {
            if let arr = envDict["colorScheme"] as? [Any], let first = arr.first as? String {
                return first.lowercased() == "dark"
            }
            return false
        }()
        let defaultDrawsBG: Bool = {
            if let arr = envDict["widgetRenderScheme"] as? [Any],
               let first = arr.first as? [String: Any] {
                return shouldDrawBackground(renderSchemeDict: first)
            }
            return true
        }()

        var permutations: [ChronoEnvironmentPermutation] = []
        permutations.reserveCapacity(totalPermutations)

        for permIdx in 0..<totalPermutations {
            var remaining = permIdx
            var stride = totalPermutations
            var isDark = defaultDark
            var drawsBG = defaultDrawsBG

            for axis in sortedAxes {
                let count = axis.values.count
                stride = max(1, stride / count)
                let choice = (remaining / stride) % count
                remaining %= stride
                let chosen = axis.values[choice]

                if axis.key == "colorScheme", let str = chosen as? String {
                    isDark = (str.lowercased() == "dark")
                } else if axis.key == "widgetRenderScheme", let dict = chosen as? [String: Any] {
                    drawsBG = shouldDrawBackground(renderSchemeDict: dict)
                }
            }
            permutations.append(ChronoEnvironmentPermutation(isDark: isDark, drawsBackground: drawsBG))
        }
        return permutations
    }

    // MARK: Modifier & Auxiliary Binary Plists

    public static func encodeArchivableLinkModifierPlist(
        url: URL,
        identity: UInt32,
        size: CGSize,
        isSensitive: Bool = false
    ) throws -> Data {
        let factory = EncodedArchivableFactory(
            modifier: EncodedArchivableLinkModifier(
                configuration: EncodedLinkConfiguration(url: url, isSensitive: isSensitive)
            ),
            identity: EncodedIdentity(value: identity),
            size: [Double(size.width), Double(size.height)]
        )
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode([factory])
    }

    public static func encodeWidgetURLModifierPlist(
        url: URL,
        identity: UInt32,
        size: CGSize
    ) throws -> Data {
        let factory = EncodedArchivableFactory(
            modifier: EncodedWidgetURLModifier(url: url),
            identity: EncodedIdentity(value: identity),
            size: [Double(size.width), Double(size.height)]
        )
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode([factory])
    }

    /// Re-targets an extracted `ArchivableFactory` binary plist (such as `SwiftUI.ArchivableButtonAppIntentModifier`)
    /// to a new `identity` and `size` while preserving all `modifier` fields verbatim.
    public static func retargetArchivableModifierPlist(
        _ factoryPlist: Data,
        identity: UInt32,
        size: CGSize
    ) throws -> Data {
        guard var array = try PropertyListSerialization.propertyList(from: factoryPlist, format: nil) as? [[String: Any]],
              !array.isEmpty else {
            throw ChronoArchiveError.invalidPropertyList("Expected [ArchivableFactory] binary plist.")
        }
        array[0]["identity"] = ["value": identity]
        array[0]["size"] = [Double(size.width), Double(size.height)]
        return try PropertyListSerialization.data(fromPropertyList: array, format: .binary, options: 0)
    }

    public static func buildAuxiliaryDataPlist(
        templateAuxiliaryPlist: Data?,
        baseDate: Date,
        reloadIntervalSeconds: Int,
        isPlaceholder: Bool,
        widgetKind: String,
        family: ChronoWidgetFamily,
        containerBundleID: String,
        extensionBundleID: String,
        entryDates: [Date],
        viewMetadata: [[String: Any]]
    ) throws -> Data {
        let entryMetadata: [[String: Any]] = entryDates.map { ["date": $0] }

        if let templateData = templateAuxiliaryPlist,
           var mutableRoot = try PropertyListSerialization.propertyList(
               from: templateData,
               options: [],
               format: nil
           ) as? [String: Any] {
            mutableRoot["creationDate"] = baseDate
            mutableRoot["entryMetadata"] = entryMetadata
            mutableRoot["viewMetadata"] = viewMetadata
            if !isPlaceholder {
                let reloadDate = baseDate.addingTimeInterval(TimeInterval(max(60, reloadIntervalSeconds)))
                mutableRoot["reloadPolicy"] = ["after": ["date": reloadDate]]
            }
            return try PropertyListSerialization.data(
                fromPropertyList: mutableRoot,
                format: .binary,
                options: 0
            )
        }

        let standaloneAux: [String: Any] = [
            "archiveVersion": 1,
            "creationDate": baseDate,
            "systemVersion": ["platform": 2, "sdk": 0x120500],
            "extensionBundle": [
                "identifier": [
                    "containerBundleIdentifier": containerBundleID,
                    "extensionBundleIdentifier": extensionBundleID,
                ],
                "version": "1.0",
            ],
            "widget": [
                "kind": widgetKind,
                "family": family.rawValue,
                "extensionBundleIdentifier": extensionBundleID,
                "containerBundleIdentifier": containerBundleID,
            ],
            "entryMetadata": entryMetadata,
            "environment": [
                "colorScheme": ["light", "dark"],
                "widgetRenderScheme": [
                    ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                ],
            ],
            "viewMetadata": viewMetadata,
        ]
        return try PropertyListSerialization.data(
            fromPropertyList: standaloneAux,
            format: .binary,
            options: 0
        )
    }

    // MARK: Private Helpers

    private struct EncodedIdentity: Codable {
        var value: UInt32
    }

    private struct EncodedLinkConfiguration: Codable {
        var url: URL
        var isSensitive: Bool
    }

    private struct EncodedArchivableLinkModifier: Codable {
        var configuration: EncodedLinkConfiguration
    }

    private struct EncodedWidgetURLModifier: Codable {
        var url: URL
    }

    private struct EncodedArchivableFactory<Modifier: Codable>: Codable {
        var modifier: Modifier
        var identity: EncodedIdentity
        var size: [Double]
    }

    private static func extractAppIntents(
        from reader: ChronoArchiveReader,
        metadata: ChronoArchiveMetadata
    ) -> [ChronoExtractedAppIntent] {
        var results: [ChronoExtractedAppIntent] = []
        var visitedStates = Set<Int>()
        var seenModifiers: [NSObject] = []

        func collectIntent(from factory: Data) {
            guard let identifier = messages(in: factory, at: 1).first,
                  let factoryID = String(data: identifier, encoding: .utf8),
                  factoryID.hasSuffix(".ArchivableButtonAppIntentModifier"),
                  let attachment = messages(in: factory, at: 2).first,
                  let plist = attachmentData(from: attachment, reader: reader),
                  !plist.isEmpty
            else { return }

            var intent = ChronoExtractedAppIntent(factoryID: factoryID, factoryPlist: plist)
            let modifier = intent.modifier
            // Match the entire modifier, excluding the enclosing factory's identity and size.
            let payload = (modifier as NSObject?) ?? (plist as NSData)
            guard !seenModifiers.contains(payload) else { return }
            seenModifiers.append(payload)
            let action = modifier?["action"] as? [String: Any]
            intent.identifier = (action?["lnAction"] as? Data).flatMap(extractLNActionIdentifier(from:))
            results.append(intent)
        }

        func scanDisplayList(_ list: Data) {
            for item in messages(in: list, at: 1) {
                for effect in messages(in: item, at: 2) {
                    for factory in messages(in: effect, at: 1, 12) {
                        collectIntent(from: factory)
                    }
                    for child in messages(in: effect, at: 2) {
                        scanDisplayList(child)
                    }
                }
                for branch in messages(in: item, at: 5, 1, 2) {
                    scanDisplayList(branch)
                }
            }
        }

        for index in metadata.stateAttachments where visitedStates.insert(index).inserted {
            guard let state = try? reader.attachmentData(at: index) else { continue }
            for list in messages(in: state, at: 2) {
                scanDisplayList(list)
            }
        }
        return results
    }

    private static func messages(in data: Data, at path: UInt64...) -> [Data] {
        path.reduce([data]) { messages, tag in
            messages.flatMap { message in
                (ChronoProtobufReader.decodeFields(from: message) ?? []).compactMap { field -> Data? in
                    guard field.tag == tag, case .lengthDelimited(let bytes) = field.value else { return nil }
                    return bytes
                }
            }
        }
    }

    private static func attachmentData(from data: Data, reader: ChronoArchiveReader) -> Data? {
        for field in ChronoProtobufReader.decodeFields(from: data) ?? [] {
            switch (field.tag, field.value) {
            case (1, .varint(let index)):
                guard let index = Int(exactly: index) else { return nil }
                return try? reader.attachmentData(at: index)
            case (2, .lengthDelimited(let bytes)):
                return bytes
            default:
                continue
            }
        }
        return nil
    }

    private static func extractLNActionIdentifier(from lnActionData: Data) -> String? {
        guard let keyed = try? PropertyListSerialization.propertyList(from: lnActionData, options: [], format: nil) as? [String: Any],
              let objects = keyed["$objects"] as? [Any],
              let top = keyed["$top"] as? [String: Any],
              let rootIdx = top["root"].flatMap(parseKeyedArchiverUID),
              objects.indices.contains(rootIdx),
              let rootObj = objects[rootIdx] as? [String: Any],
              let idIdx = rootObj["identifier"].flatMap(parseKeyedArchiverUID),
              objects.indices.contains(idIdx)
        else { return nil }
        return objects[idIdx] as? String
    }

    private static func shouldDrawBackground(renderSchemeDict: [String: Any]) -> Bool {
        let bgPolicy = renderSchemeDict["backgroundViewPolicy"] as? Int ?? 0
        let modeDict = renderSchemeDict["renderingMode"] as? [String: Any]
        let mode = modeDict?["mode"] as? Int ?? 0
        return !(bgPolicy == 1 || mode == 2)
    }

    private static func parseKeyedArchiverUID(_ value: Any) -> Int? {
        if let intVal = value as? Int {
            return intVal
        }
        let desc = String(describing: value)
        guard let range = desc.range(of: #"value\s*=\s*([0-9]+)"#, options: .regularExpression) else {
            return nil
        }
        let sub = desc[range]
        let digits = sub.filter(\.isNumber)
        return Int(digits)
    }

    private static func extractTargetSizeFromAuxiliary(_ auxPlist: Data) -> CGSize? {
        guard let root = try? PropertyListSerialization.propertyList(from: auxPlist, options: [], format: nil) as? [String: Any],
              let env = root["environment"] as? [String: Any],
              let metricsArr = env["widgetMetrics"] as? [[String: Any]],
              let opack = metricsArr.first?["opackRepresentation"] as? Data
        else {
            return nil
        }
        let ascii = String(decoding: opack, as: UTF8.self)
        guard let regex = try? NSRegularExpression(pattern: #"\{([0-9]+(?:\.[0-9]+)?),\s*([0-9]+(?:\.[0-9]+)?)\}"#),
              let match = regex.firstMatch(in: ascii, range: NSRange(ascii.startIndex..., in: ascii)),
              let wRange = Range(match.range(at: 1), in: ascii),
              let hRange = Range(match.range(at: 2), in: ascii),
              let w = Double(ascii[wRange]),
              let h = Double(ascii[hRange]),
              w > 20,
              h > 20
        else {
            return nil
        }
        return CGSize(width: w, height: h)
    }
}
