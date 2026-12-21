#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

// MARK: - ChronoProtobufEncoder

/// Lightweight Protobuf wire-format encoder tailored for `DisplayList` and `CodableAnimation` messages.
public struct ChronoProtobufEncoder: Sendable {
    private var bytes: [UInt8] = []

    public init() {}

    public var data: Data {
        Data(bytes)
    }

    public static func encode(_ body: (inout ChronoProtobufEncoder) -> Void) -> Data {
        var encoder = ChronoProtobufEncoder()
        body(&encoder)
        return encoder.data
    }

    public mutating func varintField(_ tag: UInt64, _ value: UInt64, omitZero: Bool = true) {
        if omitZero && value == 0 { return }
        appendVarint((tag << 3) | 0)
        appendVarint(value)
    }

    public mutating func boolField(_ tag: UInt64, _ value: Bool, omitFalse: Bool = true) {
        if omitFalse && !value { return }
        varintField(tag, value ? 1 : 0, omitZero: false)
    }

    /// Appends a 0-byte length-delimited message (`wireType == 2`, `length == 0`).
    /// Used for empty presence messages such as `CompositingGroup` or infinite non-reversing `RepeatAnimation`.
    public mutating func emptyField(_ tag: UInt64) {
        appendVarint((tag << 3) | 2)
        appendVarint(0)
    }

    public mutating func float32Field(_ tag: UInt64, _ value: Float, omitZero: Bool = false) {
        if omitZero && value == 0 { return }
        appendVarint((tag << 3) | 5)
        var bits = value.bitPattern.littleEndian
        withUnsafeBytes(of: &bits) { bytes.append(contentsOf: $0) }
    }

    public mutating func float64Field(_ tag: UInt64, _ value: Double, omitZero: Bool = false) {
        if omitZero && value == 0 { return }
        appendVarint((tag << 3) | 1)
        var bits = value.bitPattern.littleEndian
        withUnsafeBytes(of: &bits) { bytes.append(contentsOf: $0) }
    }

    public mutating func cgFloatField(_ tag: UInt64, _ value: CGFloat, omitZero: Bool = true) {
        if omitZero && value == 0 { return }
        if abs(value) < 65536.0 {
            float32Field(tag, Float(value), omitZero: false)
        } else {
            float64Field(tag, Double(value), omitZero: false)
        }
    }

    public mutating func stringField(_ tag: UInt64, _ value: String) {
        dataField(tag, Data(value.utf8), omitEmpty: false)
    }

    public mutating func dataField(_ tag: UInt64, _ payload: Data, omitEmpty: Bool = false) {
        if omitEmpty && payload.isEmpty { return }
        appendVarint((tag << 3) | 2)
        appendVarint(UInt64(payload.count))
        bytes.append(contentsOf: payload)
    }

    public mutating func messageField(_ tag: UInt64, _ body: (inout ChronoProtobufEncoder) -> Void) {
        let nested = Self.encode(body)
        dataField(tag, nested, omitEmpty: false)
    }

    private mutating func appendVarint(_ value: UInt64) {
        var v = value
        while v >= 0x80 {
            bytes.append(UInt8(v & 0x7F) | 0x80)
            v >>= 7
        }
        bytes.append(UInt8(v))
    }
}

// MARK: - ChronoProtobufField & ChronoProtobufReader

/// Decoded Protobuf wire field used for inspecting state headers and verifying encoded messages.
public enum ChronoProtobufValue: Sendable, Equatable {
    case varint(UInt64)
    case fixed64(UInt64)
    case lengthDelimited(Data)
    case fixed32(UInt32)

    public var floatValue: CGFloat? {
        switch self {
        case .fixed32(let bits):
            return CGFloat(Float(bitPattern: bits))
        case .fixed64(let bits):
            return CGFloat(Double(bitPattern: bits))
        default:
            return nil
        }
    }
}

public struct ChronoProtobufField: Sendable, Equatable {
    public let tag: UInt64
    public let value: ChronoProtobufValue
}

/// Minimal Protobuf wire scanner for reading `DisplayList` state sizes and inspecting encoded payloads.
public enum ChronoProtobufReader {
    public static func decodeFields(from data: Data) -> [ChronoProtobufField]? {
        let bytes = [UInt8](data)
        var offset = 0
        var fields: [ChronoProtobufField] = []

        func readVarint() -> UInt64? {
            var res: UInt64 = 0
            var shift: UInt64 = 0
            while offset < bytes.count {
                let b = bytes[offset]
                offset += 1
                res |= UInt64(b & 0x7F) << shift
                if (b & 0x80) == 0 { return res }
                shift += 7
                if shift >= 64 { return nil }
            }
            return nil
        }

        while offset < bytes.count {
            guard let key = readVarint() else { return nil }
            let tag = key >> 3
            let wire = key & 0x07
            switch wire {
            case 0:
                guard let v = readVarint() else { return nil }
                fields.append(ChronoProtobufField(tag: tag, value: .varint(v)))
            case 1:
                guard offset + 8 <= bytes.count else { return nil }
                var bits: UInt64 = 0
                for i in 0..<8 { bits |= UInt64(bytes[offset + i]) << (i * 8) }
                offset += 8
                fields.append(ChronoProtobufField(tag: tag, value: .fixed64(bits)))
            case 2:
                guard let lenU64 = readVarint(),
                      lenU64 <= UInt64(bytes.count - offset)
                else {
                    return nil
                }
                let len = Int(lenU64)
                let sub = Data(bytes[offset..<(offset + len)])
                offset += len
                fields.append(ChronoProtobufField(tag: tag, value: .lengthDelimited(sub)))
            case 5:
                guard offset + 4 <= bytes.count else { return nil }
                var bits: UInt32 = 0
                for i in 0..<4 { bits |= UInt32(bytes[offset + i]) << (i * 8) }
                offset += 4
                fields.append(ChronoProtobufField(tag: tag, value: .fixed32(bits)))
            default:
                return nil
            }
        }
        return fields
    }

    /// Extracts the root `CGSize` (Field 1) from an archived `DisplayList` state payload.
    public static func decodeStateSize(from stateData: Data) -> CGSize? {
        guard let topFields = decodeFields(from: stateData),
              let sizeField = topFields.first(where: { $0.tag == 1 }),
              case .lengthDelimited(let sizeBytes) = sizeField.value,
              let subFields = decodeFields(from: sizeBytes)
        else {
            return nil
        }
        var width: CGFloat = 0
        var height: CGFloat = 0
        for field in subFields {
            if field.tag == 1, let w = field.value.floatValue {
                width = w
            } else if field.tag == 2, let h = field.value.floatValue {
                height = h
            }
        }
        return (width > 0 && height > 0) ? CGSize(width: width, height: height) : nil
    }
}
