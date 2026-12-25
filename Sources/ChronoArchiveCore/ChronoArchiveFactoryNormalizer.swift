import Foundation

// MARK: - ChronoArchiveFactoryNormalizer

/// Rewrites `CodableViewFactory` identifier strings inside `.chrono-timeline` `DisplayList` state attachments
/// so archives authored by system `SwiftUI` / `WidgetKit` (or `ChronoArchiveKit`) can be played back directly by
/// unmodified `OpenSwiftUI._ArchivedViewStates` without `missingView` factory lookup failures.
public enum ChronoArchiveFactoryNormalizer {
    public enum FactoryRole: Sendable, Equatable {
        /// `DisplayList.Content.Value.view` (Content.Value Tag 7 -> `_ArchivableView`)
        case contentView
        /// `DisplayList.Effect.Value.view` (Effect.Value Tag 12 -> `_ArchivableViewModifier`)
        case effectModifier
    }

    /// Standard archivable view/modifier base names registered by `OpenSwiftUI` (`ViewDecoders.registerStandard`).
    public static let openSwiftUIStandardTypeNames: Set<String> = [
        "ArchivableLinkModifier",
        "ArchivableButtonAppIntentModifier",
        "ArchivableToggleAppIntentModifier",
        "ArchivableAccessibilityActionModifier",
        "ArchivableAccessibilityViewModifier",
        "InvalidatableContentModifier",
    ]

    /// Rewrites factory identifiers across all `stateAttachments` of `archiveData` using `mapper`.
    /// All non-state attachments (images, auxiliary plists, modifier binary plists) and non-factory Protobuf fields
    /// are preserved byte-for-byte.
    public static func rewriteFactoryIdentifiers(
        in archiveData: Data,
        mapper: (String, FactoryRole) -> String
    ) throws -> Data {
        let reader = try ChronoArchiveReader(data: archiveData)
        let metadata = try reader.decodeMetadata()
        let stateIndexSet = Set(metadata.stateAttachments)

        let writer = ChronoArchiveWriter()
        let lastIndex = reader.entries.count - 1

        for entry in reader.entries {
            if entry.index == lastIndex {
                // Re-append metadata JSON last without deduplication.
                continue
            }
            let payload = try reader.attachmentData(at: entry.index)
            if stateIndexSet.contains(entry.index),
               let rewrittenState = rewriteStateProtobuf(payload, mapper: mapper) {
                // Keep exact attachment slot indices aligned 1:1 with the input archive.
                _ = writer.addAttachment(rewrittenState, deduplicate: false)
            } else {
                _ = writer.addAttachment(payload, deduplicate: false)
            }
        }

        let metaPayload = try reader.attachmentData(at: lastIndex)
        _ = writer.addAttachment(metaPayload, deduplicate: false)
        return writer.finalize()
    }

    // MARK: - Recursive State & DisplayList Protobuf Rewriter

    private static func rewriteStateProtobuf(
        _ stateData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: stateData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                if field.tag == 2,
                   case .lengthDelimited(let listBytes) = field.value,
                   let rewrittenList = rewriteDisplayList(listBytes, mapper: mapper) {
                    enc.dataField(2, rewrittenList, omitEmpty: false)
                } else {
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func rewriteDisplayList(
        _ listData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: listData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                if field.tag == 1,
                   case .lengthDelimited(let itemBytes) = field.value,
                   let rewrittenItem = rewriteDisplayListItem(itemBytes, mapper: mapper) {
                    enc.dataField(1, rewrittenItem, omitEmpty: false)
                } else {
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func rewriteDisplayListItem(
        _ itemData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: itemData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                switch field.tag {
                case 1:
                    // Content wrapper { 1: Content.Value, 2: seed }
                    if case .lengthDelimited(let contentBytes) = field.value,
                       let rewritten = rewriteContentWrapper(contentBytes, mapper: mapper) {
                        enc.dataField(1, rewritten, omitEmpty: false)
                    } else {
                        appendRawField(field, to: &enc)
                    }
                case 2:
                    // Effect wrapper { 1: Effect.Value, 2: child DisplayList }
                    if case .lengthDelimited(let effectBytes) = field.value,
                       let rewritten = rewriteEffectWrapper(effectBytes, mapper: mapper) {
                        enc.dataField(2, rewritten, omitEmpty: false)
                    } else {
                        appendRawField(field, to: &enc)
                    }
                case 5:
                    // Item.Value.states { repeated 1: StateEntry { 1: StrongHash, 2: DisplayList } }
                    if case .lengthDelimited(let statesBytes) = field.value,
                       let rewritten = rewriteStatesWrapper(statesBytes, mapper: mapper) {
                        enc.dataField(5, rewritten, omitEmpty: false)
                    } else {
                        appendRawField(field, to: &enc)
                    }
                default:
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func rewriteContentWrapper(
        _ contentData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: contentData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                if field.tag == 1,
                   case .lengthDelimited(let valBytes) = field.value,
                   let valFields = ChronoProtobufReader.decodeFields(from: valBytes) {
                    let rewrittenVal = ChronoProtobufEncoder.encode { valEnc in
                        for vf in valFields {
                            if vf.tag == 7,
                               case .lengthDelimited(let factoryBytes) = vf.value,
                               let rewrittenFactory = rewriteCodableViewFactory(factoryBytes, role: .contentView, mapper: mapper) {
                                valEnc.dataField(7, rewrittenFactory, omitEmpty: false)
                            } else if vf.tag == 6,
                                      case .lengthDelimited(let subList) = vf.value,
                                      let rewrittenSub = rewriteDisplayList(subList, mapper: mapper) {
                                // Content.Value.drawing / nested list if present
                                valEnc.dataField(6, rewrittenSub, omitEmpty: false)
                            } else {
                                appendRawField(vf, to: &valEnc)
                            }
                        }
                    }
                    enc.dataField(1, rewrittenVal, omitEmpty: false)
                } else {
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func rewriteEffectWrapper(
        _ effectData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: effectData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                switch field.tag {
                case 1:
                    // Effect.Value { 6: Mask { 1: DisplayList }, 12: CodableViewFactory, ... }
                    if case .lengthDelimited(let valBytes) = field.value,
                       let valFields = ChronoProtobufReader.decodeFields(from: valBytes) {
                        let rewrittenVal = ChronoProtobufEncoder.encode { valEnc in
                            for vf in valFields {
                                if vf.tag == 12,
                                   case .lengthDelimited(let factoryBytes) = vf.value,
                                   let rewrittenFactory = rewriteCodableViewFactory(factoryBytes, role: .effectModifier, mapper: mapper) {
                                    valEnc.dataField(12, rewrittenFactory, omitEmpty: false)
                                } else if vf.tag == 6,
                                          case .lengthDelimited(let maskBytes) = vf.value,
                                          let maskFields = ChronoProtobufReader.decodeFields(from: maskBytes) {
                                    let rewrittenMask = ChronoProtobufEncoder.encode { maskEnc in
                                        for mf in maskFields {
                                            if mf.tag == 1,
                                               case .lengthDelimited(let maskList) = mf.value,
                                               let rewrittenMaskList = rewriteDisplayList(maskList, mapper: mapper) {
                                                maskEnc.dataField(1, rewrittenMaskList, omitEmpty: false)
                                            } else {
                                                appendRawField(mf, to: &maskEnc)
                                            }
                                        }
                                    }
                                    valEnc.dataField(6, rewrittenMask, omitEmpty: false)
                                } else {
                                    appendRawField(vf, to: &valEnc)
                                }
                            }
                        }
                        enc.dataField(1, rewrittenVal, omitEmpty: false)
                    } else {
                        appendRawField(field, to: &enc)
                    }
                case 2:
                    // Child DisplayList
                    if case .lengthDelimited(let childListBytes) = field.value,
                       let rewrittenChildList = rewriteDisplayList(childListBytes, mapper: mapper) {
                        enc.dataField(2, rewrittenChildList, omitEmpty: false)
                    } else {
                        appendRawField(field, to: &enc)
                    }
                default:
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func rewriteStatesWrapper(
        _ statesData: Data,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: statesData) else { return nil }
        return ChronoProtobufEncoder.encode { encoder in
            for field in fields {
                // Both StateEntry and the root state store their DisplayList in field 2.
                if field.tag == 1, case .lengthDelimited(let entry) = field.value,
                   let rewritten = rewriteStateProtobuf(entry, mapper: mapper) {
                    encoder.dataField(1, rewritten)
                } else {
                    appendRawField(field, to: &encoder)
                }
            }
        }
    }

    private static func rewriteCodableViewFactory(
        _ factoryData: Data,
        role: FactoryRole,
        mapper: (String, FactoryRole) -> String
    ) -> Data? {
        guard let fields = ChronoProtobufReader.decodeFields(from: factoryData) else {
            return nil
        }
        return ChronoProtobufEncoder.encode { enc in
            for field in fields {
                if field.tag == 1,
                   case .lengthDelimited(let idBytes) = field.value,
                   let rawID = String(data: idBytes, encoding: .utf8) {
                    let mapped = mapper(rawID, role)
                    enc.stringField(1, mapped)
                } else {
                    appendRawField(field, to: &enc)
                }
            }
        }
    }

    private static func appendRawField(_ field: ChronoProtobufField, to enc: inout ChronoProtobufEncoder) {
        switch field.value {
        case .varint(let v):
            enc.varintField(field.tag, v, omitZero: false)
        case .fixed32(let bits):
            enc.float32Field(field.tag, Float(bitPattern: bits), omitZero: false)
        case .fixed64(let bits):
            enc.float64Field(field.tag, Double(bitPattern: bits), omitZero: false)
        case .lengthDelimited(let bytes):
            enc.dataField(field.tag, bytes, omitEmpty: false)
        }
    }
}
