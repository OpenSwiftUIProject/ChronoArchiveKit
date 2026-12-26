#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

// MARK: - ChronoLiveActivitySurface

/// Presentation surfaces encoded inside an iOS Live Activity `.activity-archive` (`0xD1561A71`).
public enum ChronoLiveActivitySurface: String, Codable, Sendable, CaseIterable, Hashable {
    case lockScreenBanner
    case supplementalSmall
    case dynamicIslandExpanded
    case dynamicIslandCompactLeading
    case dynamicIslandCompactTrailing
    case dynamicIslandMinimal

    public var displayName: String {
        switch self {
        case .lockScreenBanner:
            return "Lock Screen"
        case .supplementalSmall:
            return "Smart Stack"
        case .dynamicIslandExpanded:
            return "Expanded Island"
        case .dynamicIslandCompactLeading:
            return "Compact Leading"
        case .dynamicIslandCompactTrailing:
            return "Compact Trailing"
        case .dynamicIslandMinimal:
            return "Minimal"
        }
    }

    public var isDynamicIsland: Bool {
        switch self {
        case .dynamicIslandExpanded,
             .dynamicIslandCompactLeading,
             .dynamicIslandCompactTrailing,
             .dynamicIslandMinimal:
            return true
        case .lockScreenBanner, .supplementalSmall:
            return false
        }
    }

    public var defaultPointSize: CGSize {
        switch self {
        case .lockScreenBanner:
            return CGSize(width: 374, height: 144)
        case .supplementalSmall:
            return CGSize(width: 158, height: 74)
        case .dynamicIslandExpanded:
            return CGSize(width: 374, height: 148)
        case .dynamicIslandCompactLeading:
            return CGSize(width: 64, height: 36.666666666666664)
        case .dynamicIslandCompactTrailing:
            return CGSize(width: 56, height: 36.666666666666664)
        case .dynamicIslandMinimal:
            return CGSize(width: 36, height: 36.666666666666664)
        }
    }

    public var defaultCornerRadius: Double {
        switch self {
        case .lockScreenBanner:
            return 23.5
        case .supplementalSmall:
            return 18.0
        case .dynamicIslandExpanded:
            return 48.0
        case .dynamicIslandCompactLeading,
             .dynamicIslandCompactTrailing,
             .dynamicIslandMinimal:
            return 18.333333333333332
        }
    }

    /// Raw slot index in `WidgetKit.JindoViewTag` order (`0`..`3`), or `nil` for non-Dynamic-Island surfaces.
    public var jindoSlotIndex: Int? {
        switch self {
        case .dynamicIslandExpanded: return 0
        case .dynamicIslandCompactLeading: return 1
        case .dynamicIslandCompactTrailing: return 2
        case .dynamicIslandMinimal: return 3
        case .lockScreenBanner, .supplementalSmall: return nil
        }
    }

    /// All four Dynamic Island surfaces in `WidgetKit.JindoViewTag` archive order.
    public static let jindoSlotOrder: [ChronoLiveActivitySurface] = [
        .dynamicIslandExpanded,
        .dynamicIslandCompactLeading,
        .dynamicIslandCompactTrailing,
        .dynamicIslandMinimal,
    ]
}

// MARK: - ChronoLiveActivityEnvironmentPermutation

/// Resolved host environment variant for an individual Live Activity state slot.
public struct ChronoLiveActivityEnvironmentPermutation: Sendable, Hashable, Equatable {
    public var isDark: Bool
    public var isLuminanceReduced: Bool
    public var redactionReasons: Int
    public var drawsBackground: Bool

    public init(
        isDark: Bool,
        isLuminanceReduced: Bool = false,
        redactionReasons: Int = 0,
        drawsBackground: Bool = true
    ) {
        self.isDark = isDark
        self.isLuminanceReduced = isLuminanceReduced
        self.redactionReasons = redactionReasons
        self.drawsBackground = drawsBackground
    }

    public var isPlaceholderRedacted: Bool {
        (redactionReasons & 1) != 0
    }

    public var isPrivacyRedacted: Bool {
        (redactionReasons & 2) != 0
    }
}

// MARK: - ChronoExtractedLiveActivityTemplate

/// Metadata extracted from a system-generated template `.activity-archive` (`0xD1561A71` with JSON `CompositeViewStates.Metadata`).
public struct ChronoExtractedLiveActivityTemplate: Sendable {
    public var activityID: String?
    public var payloadID: String
    public var isAlerting: Bool
    public var isChatty: Bool
    public var archivedFamily: Int
    public var startViewIndexForRight: Int
    public var hasDynamicIsland: Bool
    public var jindoWidgetURL: String?
    public var leftPermutations: [ChronoLiveActivityEnvironmentPermutation]
    public var rightPermutations: [ChronoLiveActivityEnvironmentPermutation]
    public var surfaceSizes: [ChronoLiveActivitySurface: CGSize]
    public var surfaceCornerRadii: [ChronoLiveActivitySurface: Double]
    public var auxiliaryJSON: Data
    public var appIntents: [ChronoExtractedAppIntent]
    public var archiveMetadata: ChronoArchiveMetadata

    public var primaryLeftSurface: ChronoLiveActivitySurface {
        archivedFamily == 0 ? .supplementalSmall : .lockScreenBanner
    }

    public init(
        activityID: String?,
        payloadID: String,
        isAlerting: Bool,
        isChatty: Bool,
        archivedFamily: Int,
        startViewIndexForRight: Int,
        hasDynamicIsland: Bool,
        jindoWidgetURL: String?,
        leftPermutations: [ChronoLiveActivityEnvironmentPermutation],
        rightPermutations: [ChronoLiveActivityEnvironmentPermutation],
        surfaceSizes: [ChronoLiveActivitySurface: CGSize],
        surfaceCornerRadii: [ChronoLiveActivitySurface: Double],
        auxiliaryJSON: Data,
        appIntents: [ChronoExtractedAppIntent] = [],
        archiveMetadata: ChronoArchiveMetadata
    ) {
        self.activityID = activityID
        self.payloadID = payloadID
        self.isAlerting = isAlerting
        self.isChatty = isChatty
        self.archivedFamily = archivedFamily
        self.startViewIndexForRight = startViewIndexForRight
        self.hasDynamicIsland = hasDynamicIsland
        self.jindoWidgetURL = jindoWidgetURL
        self.leftPermutations = leftPermutations
        self.rightPermutations = rightPermutations
        self.surfaceSizes = surfaceSizes
        self.surfaceCornerRadii = surfaceCornerRadii
        self.auxiliaryJSON = auxiliaryJSON
        self.appIntents = appIntents
        self.archiveMetadata = archiveMetadata
    }
}

// MARK: - ChronoLiveActivityTemplateExtractor

/// Inspects and splices `CompositeViewStates<ActivityViewStates, JindoViewStates>.Metadata` JSON attachments
/// inside `0xD1561A71` `.activity-archive` containers.
public enum ChronoLiveActivityTemplateExtractor {
    /// Returns `true` when `archiveData` is a `0xD1561A71` archive whose `dataAttachment` contains Live Activity `CompositeViewStates` JSON.
    public static func isLiveActivityArchive(_ archiveData: Data) -> Bool {
        guard let reader = try? ChronoArchiveReader(data: archiveData),
              let meta = try? reader.decodeMetadata(),
              let auxIdx = meta.dataAttachment,
              let auxSlice = try? reader.attachmentData(at: auxIdx),
              let firstNonWS = auxSlice.first(where: { $0 != 0x20 && $0 != 0x0A && $0 != 0x0D && $0 != 0x09 }),
              firstNonWS == UInt8(ascii: "{"),
              let root = (try? JSONSerialization.jsonObject(with: auxSlice)) as? [String: Any]
        else {
            return false
        }
        return root["left"] is [String: Any] && (root["startViewIndexForRight"] != nil || root["payloadID"] != nil)
    }

    /// Extracts environment permutations, surface dimensions, corner radii, activity identifiers, and seeded App Intents from a template `.activity-archive`.
    public static func extract(from archiveData: Data) -> ChronoExtractedLiveActivityTemplate? {
        guard let reader = try? ChronoArchiveReader(data: archiveData),
              let meta = try? reader.decodeMetadata(),
              let auxIdx = meta.dataAttachment,
              let auxJSON = try? reader.attachmentData(at: auxIdx),
              let firstNonWS = auxJSON.first(where: { $0 != 0x20 && $0 != 0x0A && $0 != 0x0D && $0 != 0x09 }),
              firstNonWS == UInt8(ascii: "{"),
              let root = (try? JSONSerialization.jsonObject(with: auxJSON)) as? [String: Any],
              let left = root["left"] as? [String: Any]
        else {
            return nil
        }

        let activityID = left["id"] as? String
        let payloadID = (root["payloadID"] as? String) ?? UUID().uuidString
        let isAlerting = (root["isAlerting"] as? Bool) ?? false
        let isChatty = (root["isChatty"] as? Bool) ?? false
        let archivedFamily = (left["archivedFamily"] as? Int) ?? 1

        let leftEnv = left["environment"] as? [String: Any]
        let leftPerms = resolvePermutations(environmentDict: leftEnv, defaultDark: false)

        let startRight = (root["startViewIndexForRight"] as? Int) ?? leftPerms.count
        let right = root["right"] as? [String: Any]
        let hasDynamicIsland = (right != nil)
        let rightPerms: [ChronoLiveActivityEnvironmentPermutation]
        if let right {
            rightPerms = resolvePermutations(
                environmentDict: right["environment"] as? [String: Any],
                defaultDark: true
            )
        } else {
            rightPerms = []
        }

        var sizes: [ChronoLiveActivitySurface: CGSize] = [:]
        var radii: [ChronoLiveActivitySurface: Double] = [:]

        let primaryLeft: ChronoLiveActivitySurface = (archivedFamily == 0) ? .supplementalSmall : .lockScreenBanner
        let leftEntryMap = decodeEntryMetadataMap(left["viewEntryMetadataByViewIndex"])
        if let firstLeftMeta = leftEntryMap[0] ?? leftEntryMap.values.first {
            if let sz = parseBoundsSize(from: firstLeftMeta) {
                sizes[primaryLeft] = sz
            }
            if let cr = parseCornerRadius(from: firstLeftMeta) {
                radii[primaryLeft] = cr
            }
        }
        if sizes[primaryLeft] == nil,
           let firstStateAtt = meta.stateAttachments.first,
           let slice = try? reader.attachmentData(at: firstStateAtt),
           let decoded = ChronoProtobufReader.decodeStateSize(from: slice),
           decoded.width > 10, decoded.height > 10 {
            sizes[primaryLeft] = decoded
        }

        if let right {
            let rightEntryMap = decodeEntryMetadataMap(right["viewEntryMetadataByViewIndex"])
            let stride = max(1, rightPerms.count)
            for surface in ChronoLiveActivitySurface.jindoSlotOrder {
                guard let slot = surface.jindoSlotIndex else { continue }
                let localIdx = slot * stride
                if let entryMeta = rightEntryMap[localIdx] {
                    if let sz = parseBoundsSize(from: entryMeta) {
                        sizes[surface] = sz
                    }
                    if let cr = parseCornerRadius(from: entryMeta) {
                        radii[surface] = cr
                    }
                }
                if sizes[surface] == nil {
                    let globalStateIdx = startRight + localIdx
                    if meta.stateAttachments.indices.contains(globalStateIdx),
                       let slice = try? reader.attachmentData(at: meta.stateAttachments[globalStateIdx]),
                       let decoded = ChronoProtobufReader.decodeStateSize(from: slice),
                       decoded.width > 4, decoded.height > 4 {
                        sizes[surface] = decoded
                    }
                }
            }
        }

        let jindoURL: String? = {
            guard let right else { return nil }
            if let str = right["widgetURL"] as? String { return str }
            if let dict = right["widgetURL"] as? [String: Any] {
                return dict["relative"] as? String
            }
            return nil
        }()

        return ChronoExtractedLiveActivityTemplate(
            activityID: activityID,
            payloadID: payloadID,
            isAlerting: isAlerting,
            isChatty: isChatty,
            archivedFamily: archivedFamily,
            startViewIndexForRight: startRight,
            hasDynamicIsland: hasDynamicIsland,
            jindoWidgetURL: jindoURL,
            leftPermutations: leftPerms,
            rightPermutations: rightPerms,
            surfaceSizes: sizes,
            surfaceCornerRadii: radii,
            auxiliaryJSON: auxJSON,
            appIntents: ChronoTemplateExtractor.extractAppIntents(from: archiveData),
            archiveMetadata: meta
        )
    }

    /// Resolves the lexicographical cartesian product of `WidgetEnvironment` axes for `left` or `right` Live Activity states.
    public static func resolvePermutations(
        environmentDict: [String: Any]?,
        defaultDark: Bool
    ) -> [ChronoLiveActivityEnvironmentPermutation] {
        guard let envDict = environmentDict else {
            if defaultDark {
                return [ChronoLiveActivityEnvironmentPermutation(isDark: true)]
            }
            return [
                ChronoLiveActivityEnvironmentPermutation(isDark: false),
                ChronoLiveActivityEnvironmentPermutation(isDark: true),
            ]
        }

        let sortedAxes: [(key: String, values: [Any])] = envDict.keys.sorted().compactMap { key in
            guard let arr = envDict[key] as? [Any], arr.count > 1 else { return nil }
            return (key, arr)
        }

        var resolvedDefaultDark = defaultDark
        if let arr = envDict["colorScheme"] as? [Any], arr.count == 1, let str = arr[0] as? String {
            resolvedDefaultDark = (str.lowercased() == "dark")
        }
        var resolvedDefaultLum = false
        if let arr = envDict["isLuminanceReduced"] as? [Any], arr.count == 1, let b = extractBool(arr[0]) {
            resolvedDefaultLum = b
        }
        var resolvedDefaultRedaction = 0
        if let arr = envDict["redactionReasons"] as? [Any], arr.count == 1, let r = arr[0] as? Int {
            resolvedDefaultRedaction = r
        }
        var resolvedDefaultDrawsBG = true
        if let arr = envDict["widgetRenderScheme"] as? [Any], arr.count == 1, let d = arr[0] as? [String: Any] {
            resolvedDefaultDrawsBG = shouldDrawBackground(d)
        }

        let total = sortedAxes.reduce(1) { $0 * $1.values.count }
        guard total > 0 else {
            return [
                ChronoLiveActivityEnvironmentPermutation(
                    isDark: resolvedDefaultDark,
                    isLuminanceReduced: resolvedDefaultLum,
                    redactionReasons: resolvedDefaultRedaction,
                    drawsBackground: resolvedDefaultDrawsBG
                ),
            ]
        }

        var result: [ChronoLiveActivityEnvironmentPermutation] = []
        result.reserveCapacity(total)

        for permIdx in 0..<total {
            var remaining = permIdx
            var stride = total
            var isDark = resolvedDefaultDark
            var isLum = resolvedDefaultLum
            var redaction = resolvedDefaultRedaction
            var drawsBG = resolvedDefaultDrawsBG

            for axis in sortedAxes {
                let count = axis.values.count
                stride = max(1, stride / count)
                let choice = (remaining / stride) % count
                remaining %= stride
                let chosen = axis.values[choice]

                switch axis.key {
                case "colorScheme":
                    if let str = chosen as? String {
                        isDark = (str.lowercased() == "dark")
                    }
                case "isLuminanceReduced":
                    if let b = extractBool(chosen) {
                        isLum = b
                    }
                case "redactionReasons":
                    if let r = chosen as? Int {
                        redaction = r
                    }
                case "widgetRenderScheme":
                    if let dict = chosen as? [String: Any] {
                        drawsBG = shouldDrawBackground(dict)
                    }
                default:
                    break
                }
            }

            result.append(ChronoLiveActivityEnvironmentPermutation(
                isDark: isDark,
                isLuminanceReduced: isLum,
                redactionReasons: redaction,
                drawsBackground: drawsBG
            ))
        }

        return result
    }

    /// Splices updated per-state surface bounds, corner radii, URL, and key color into a template `CompositeViewStates` JSON
    /// (or builds a standalone iOS 18.5-compatible `CompositeViewStates` JSON when `templateAuxiliaryJSON` is `nil`).
    public static func buildCompositeMetadataJSON(
        templateAuxiliaryJSON: Data?,
        activityID: String,
        payloadID: String,
        isAlerting: Bool,
        isChatty: Bool,
        archivedFamily: Int,
        leftStateCount: Int,
        leftSize: CGSize,
        leftCornerRadius: Double,
        leftContainsPrivacy: Bool,
        leftBackgroundTintRGBA: [Double]?,
        hasDynamicIsland: Bool,
        rightPermutationsCount: Int,
        jindoSizes: [ChronoLiveActivitySurface: CGSize],
        jindoCornerRadii: [ChronoLiveActivitySurface: Double],
        jindoContainsPrivacy: [ChronoLiveActivitySurface: Bool],
        jindoWidgetURL: String?,
        jindoKeyColorRGBA: [Double]?
    ) throws -> Data {
        func makeEntryDict(
            existing: [String: Any]?,
            size: CGSize,
            cornerRadius: Double,
            family: Int,
            hasPrivacy: Bool,
            backgroundTint: [Double]?
        ) -> [String: Any] {
            var dict = existing ?? [:]
            dict["archivedFamily"] = family
            dict["containsPrivacyRedactions"] = hasPrivacy
            dict["metrics"] = [
                "bounds": [
                    [0.0, 0.0],
                    [Double(size.width), Double(size.height)],
                ],
                "cornerRadius": cornerRadius,
            ]
            if let backgroundTint, backgroundTint.count == 4 {
                dict["backgroundTintColor"] = ["resolved": backgroundTint]
            }
            return dict
        }

        if let templateAuxiliaryJSON,
           var root = (try? JSONSerialization.jsonObject(with: templateAuxiliaryJSON)) as? [String: Any],
           var left = root["left"] as? [String: Any] {
            let existingLeftMap = decodeEntryMetadataMap(left["viewEntryMetadataByViewIndex"])
            let leftUsesArray = left["viewEntryMetadataByViewIndex"] is [Any]
            var newLeftDict: [String: Any] = [:]
            var newLeftArray: [Any] = []

            for idx in 0..<leftStateCount {
                let entry = makeEntryDict(
                    existing: existingLeftMap[idx],
                    size: leftSize,
                    cornerRadius: leftCornerRadius,
                    family: archivedFamily,
                    hasPrivacy: leftContainsPrivacy,
                    backgroundTint: leftBackgroundTintRGBA
                )
                newLeftDict["\(idx)"] = entry
                newLeftArray.append(idx)
                newLeftArray.append(entry)
            }
            left["viewEntryMetadataByViewIndex"] = leftUsesArray ? newLeftArray : newLeftDict
            root["left"] = left
            root["startViewIndexForRight"] = leftStateCount

            if hasDynamicIsland, var right = root["right"] as? [String: Any] {
                let existingRightMap = decodeEntryMetadataMap(right["viewEntryMetadataByViewIndex"])
                let rightUsesArray = right["viewEntryMetadataByViewIndex"] is [Any]
                var newRightDict: [String: Any] = [:]
                var newRightArray: [Any] = []
                let stride = max(1, rightPermutationsCount)

                for surface in ChronoLiveActivitySurface.jindoSlotOrder {
                    guard let slot = surface.jindoSlotIndex else { continue }
                    let sz = jindoSizes[surface] ?? surface.defaultPointSize
                    let cr = jindoCornerRadii[surface] ?? surface.defaultCornerRadius
                    let priv = jindoContainsPrivacy[surface] ?? false
                    for p in 0..<stride {
                        let localIdx = slot * stride + p
                        let entry = makeEntryDict(
                            existing: existingRightMap[localIdx],
                            size: sz,
                            cornerRadius: cr,
                            family: 1,
                            hasPrivacy: priv,
                            backgroundTint: nil
                        )
                        newRightDict["\(localIdx)"] = entry
                        newRightArray.append(localIdx)
                        newRightArray.append(entry)
                    }
                }
                right["viewEntryMetadataByViewIndex"] = rightUsesArray ? newRightArray : newRightDict
                if let jindoWidgetURL, !jindoWidgetURL.isEmpty {
                    right["widgetURL"] = jindoWidgetURL
                }
                if let jindoKeyColorRGBA, jindoKeyColorRGBA.count == 4 {
                    right["keyColor"] = ["resolved": jindoKeyColorRGBA]
                }
                root["right"] = right
            }

            return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
        }

        // Standalone synthesis (e.g. macOS/Linux server or unit tests without a system shell template)
        var leftMeta: [String: Any] = [:]
        for idx in 0..<leftStateCount {
            leftMeta["\(idx)"] = makeEntryDict(
                existing: nil,
                size: leftSize,
                cornerRadius: leftCornerRadius,
                family: archivedFamily,
                hasPrivacy: leftContainsPrivacy,
                backgroundTint: leftBackgroundTintRGBA
            )
        }

        var root: [String: Any] = [
            "payloadID": payloadID,
            "isAlerting": isAlerting,
            "isChatty": isChatty,
            "startViewIndexForRight": leftStateCount,
            "left": [
                "id": activityID,
                "archivedFamily": archivedFamily,
                "viewTags": [["listItem": [String: Any]()]],
                "environment": [
                    "colorScheme": ["light", "dark"],
                    "widgetRenderScheme": [
                        ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                    ],
                ],
                "viewEntryMetadataByViewIndex": leftMeta,
            ],
        ]

        if hasDynamicIsland {
            let stride = max(1, rightPermutationsCount)
            var rightMeta: [String: Any] = [:]
            for surface in ChronoLiveActivitySurface.jindoSlotOrder {
                guard let slot = surface.jindoSlotIndex else { continue }
                let sz = jindoSizes[surface] ?? surface.defaultPointSize
                let cr = jindoCornerRadii[surface] ?? surface.defaultCornerRadius
                let priv = jindoContainsPrivacy[surface] ?? false
                for p in 0..<stride {
                    let localIdx = slot * stride + p
                    rightMeta["\(localIdx)"] = makeEntryDict(
                        existing: nil,
                        size: sz,
                        cornerRadius: cr,
                        family: 1,
                        hasPrivacy: priv,
                        backgroundTint: nil
                    )
                }
            }
            var rightDict: [String: Any] = [
                "environment": [
                    "colorScheme": ["dark"],
                    "widgetRenderScheme": [
                        ["backgroundViewPolicy": 0, "renderingMode": ["mode": 0]],
                    ],
                ],
                "viewEntryMetadataByViewIndex": rightMeta,
            ]
            if let jindoWidgetURL, !jindoWidgetURL.isEmpty {
                rightDict["widgetURL"] = jindoWidgetURL
            }
            if let jindoKeyColorRGBA, jindoKeyColorRGBA.count == 4 {
                rightDict["keyColor"] = ["resolved": jindoKeyColorRGBA]
            }
            root["right"] = rightDict
        }

        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    // MARK: Private Helpers

    private static func decodeEntryMetadataMap(_ raw: Any?) -> [Int: [String: Any]] {
        var result: [Int: [String: Any]] = [:]
        if let dict = raw as? [String: Any] {
            for (k, v) in dict {
                if let idx = Int(k), let sub = v as? [String: Any] {
                    result[idx] = sub
                }
            }
        } else if let arr = raw as? [Any] {
            var i = 0
            while i + 1 < arr.count {
                if let idx = arr[i] as? Int, let sub = arr[i + 1] as? [String: Any] {
                    result[idx] = sub
                    i += 2
                } else {
                    i += 1
                }
            }
        }
        return result
    }

    private static func parseBoundsSize(from entryDict: [String: Any]) -> CGSize? {
        guard let metrics = entryDict["metrics"] as? [String: Any],
              let bounds = metrics["bounds"] as? [Any],
              bounds.count == 2,
              let sizePair = bounds[1] as? [Any],
              sizePair.count == 2,
              let w = toDouble(sizePair[0]),
              let h = toDouble(sizePair[1]),
              w > 2, h > 2
        else {
            return nil
        }
        return CGSize(width: w, height: h)
    }

    private static func parseCornerRadius(from entryDict: [String: Any]) -> Double? {
        guard let metrics = entryDict["metrics"] as? [String: Any],
              let cr = metrics["cornerRadius"]
        else {
            return nil
        }
        return toDouble(cr)
    }

    private static func toDouble(_ value: Any) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let f = value as? Float { return Double(f) }
        return nil
    }

    private static func extractBool(_ value: Any) -> Bool? {
        if let b = value as? Bool { return b }
        if let i = value as? Int { return i != 0 }
        if let dict = value as? [String: Any], let raw = dict["rawValue"] {
            if let b = raw as? Bool { return b }
            if let i = raw as? Int { return i != 0 }
        }
        return nil
    }

    private static func shouldDrawBackground(_ renderSchemeDict: [String: Any]) -> Bool {
        let bgPolicy = renderSchemeDict["backgroundViewPolicy"] as? Int ?? 0
        let modeDict = renderSchemeDict["renderingMode"] as? [String: Any]
        let mode = modeDict?["mode"] as? Int ?? 0
        return !(bgPolicy == 1 || mode == 2)
    }
}
