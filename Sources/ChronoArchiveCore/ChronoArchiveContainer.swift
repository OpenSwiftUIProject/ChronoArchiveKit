import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

// MARK: - ChronoArchiveError

/// Errors thrown while reading, validating, or compiling `.chrono-timeline` binary archives.
public enum ChronoArchiveError: LocalizedError, Sendable, Equatable {
    case invalidDataLength(Int)
    case unalignedArchiveSize(Int)
    case invalidMagic(UInt32)
    case invalidAttachmentTable(count: Int, tableOffset: Int)
    case attachmentOutOfBounds(index: Int, offset: Int, size: Int)
    case invalidMetadataJSON(String)
    case invalidPropertyList(String)
    case rasterizationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidDataLength(let count):
            return "Archive data is too short (\(count) bytes; minimum is 24 bytes)."
        case .unalignedArchiveSize(let count):
            return "Archive byte count (\(count)) is not 8-byte aligned."
        case .invalidMagic(let magic):
            return String(format: "Unexpected archive trailer magic 0x%08X (expected 0xD1561A71).", magic)
        case .invalidAttachmentTable(let count, let offset):
            return "Invalid attachment directory (count=\(count), tableOffset=\(offset))."
        case .attachmentOutOfBounds(let index, let offset, let size):
            return "Attachment #\(index) slice [\(offset)..<\(offset + size)] exceeds archive bounds."
        case .invalidMetadataJSON(let detail):
            return "Failed to decode trailing archive metadata JSON: \(detail)"
        case .invalidPropertyList(let detail):
            return "Invalid binary property list payload: \(detail)"
        case .rasterizationFailed(let detail):
            return "Failed to rasterize layer bitmap: \(detail)"
        }
    }
}

// MARK: - ChronoArchiveMetadata

/// Trailing JSON metadata record stored as the final attachment of a `.chrono-timeline` archive.
public struct ChronoArchiveMetadata: Codable, Sendable, Equatable {
    public var majorVersion: Int
    public var stateAttachments: [Int]
    public var stableIDsAttachment: Int?
    public var dataAttachment: Int?
    public var archiveID: UUID
    public var deploymentVersion: Int?
    public var linkedOnVersion: Int?
    public var encodingStyle: Int?
    public var preferredBundleLanguage: String?
    public var preferredCompositionLanguage: Int?

    public init(
        majorVersion: Int = 13,
        stateAttachments: [Int],
        stableIDsAttachment: Int? = nil,
        dataAttachment: Int? = nil,
        archiveID: UUID = UUID(),
        deploymentVersion: Int? = 2,
        linkedOnVersion: Int? = nil,
        encodingStyle: Int? = nil,
        preferredBundleLanguage: String? = "en",
        preferredCompositionLanguage: Int? = 0
    ) {
        self.majorVersion = majorVersion
        self.stateAttachments = stateAttachments
        self.stableIDsAttachment = stableIDsAttachment
        self.dataAttachment = dataAttachment
        self.archiveID = archiveID
        self.deploymentVersion = deploymentVersion
        self.linkedOnVersion = linkedOnVersion
        self.encodingStyle = encodingStyle
        self.preferredBundleLanguage = preferredBundleLanguage
        self.preferredCompositionLanguage = preferredCompositionLanguage
    }
}

// MARK: - ChronoArchiveWriter

/// Pure-Swift `0xD1561A71` `.chrono-timeline` binary archive container writer.
///
/// Layout overview:
/// - `16` leading zero header bytes (`0x00 ..< 0x10`)
/// - Sequential 16-byte aligned attachment payloads
/// - Contiguous directory table of `(offset: UInt64, size: UInt64)` little-endian entries
/// - 8-byte trailer: `(attachmentCount: UInt32, magic: 0xD1561A71)`
public final class ChronoArchiveWriter {
    public static let archiveMagic: UInt32 = 0xD1561A71

    private var buffer = Data()
    private var table: [(offset: UInt64, size: UInt64)] = []
    #if canImport(CryptoKit)
    private var indexByDigest: [SHA256Digest: Int] = [:]
    #else
    private var indexByPayload: [Data: Int] = [:]
    #endif
    private var isFinalized = false

    public init() {}

    /// Number of unique attachment records currently stored in the archive.
    public var attachmentCount: Int {
        table.count
    }

    /// Appends an attachment payload (with optional content-addressed deduplication) and returns its attachment index.
    @discardableResult
    public func addAttachment(_ payload: Data, deduplicate: Bool = true) -> Int {
        precondition(!isFinalized, "Cannot append attachments after finalizing ChronoArchiveWriter.")
        #if canImport(CryptoKit)
        let digest = SHA256.hash(data: payload)
        if deduplicate, let existing = indexByDigest[digest] {
            return existing
        }
        #else
        if deduplicate, let existing = indexByPayload[payload] {
            return existing
        }
        #endif

        if buffer.isEmpty {
            buffer.append(Data(repeating: 0, count: 16))
        }

        let offset = UInt64(buffer.count)
        let size = UInt64(payload.count)
        buffer.append(payload)

        let padding = Int(((size + 15) & ~15) - size)
        if padding > 0 {
            buffer.append(Data(repeating: 0, count: padding))
        }

        let index = table.count
        table.append((offset: offset, size: size))
        if deduplicate {
            #if canImport(CryptoKit)
            indexByDigest[digest] = index
            #else
            indexByPayload[payload] = index
            #endif
        }
        return index
    }

    /// Finalizes the directory table and `0xD1561A71` trailer, returning the serialized `.chrono-timeline` data.
    public func finalize() -> Data {
        if !isFinalized {
            if buffer.isEmpty {
                buffer.append(Data(repeating: 0, count: 16))
            }
            for entry in table {
                var offLE = entry.offset.littleEndian
                var sizeLE = entry.size.littleEndian
                withUnsafeBytes(of: &offLE) { buffer.append(contentsOf: $0) }
                withUnsafeBytes(of: &sizeLE) { buffer.append(contentsOf: $0) }
            }
            var countLE = UInt32(table.count).littleEndian
            var magicLE = Self.archiveMagic.littleEndian
            withUnsafeBytes(of: &countLE) { buffer.append(contentsOf: $0) }
            withUnsafeBytes(of: &magicLE) { buffer.append(contentsOf: $0) }
            isFinalized = true
        }
        return buffer
    }
}

// MARK: - ChronoArchiveReader

/// Reader and validator for `0xD1561A71` `.chrono-timeline` binary archives.
public struct ChronoArchiveReader: Sendable {
    public struct AttachmentEntry: Sendable, Equatable {
        public let index: Int
        public let offset: Int
        public let size: Int
    }

    public let data: Data
    public let entries: [AttachmentEntry]

    /// Fast boolean check verifying 8-byte alignment and the trailing `0xD1561A71` magic word.
    public static func isValidArchive(_ data: Data) -> Bool {
        (try? ChronoArchiveReader(data: data)) != nil
    }

    public init(data: Data) throws {
        guard data.count >= 24 else {
            throw ChronoArchiveError.invalidDataLength(data.count)
        }
        guard data.count.isMultiple(of: 8) else {
            throw ChronoArchiveError.unalignedArchiveSize(data.count)
        }

        let magic: UInt32 = data.withUnsafeBytes { raw in
            UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: data.count - 4, as: UInt32.self))
        }
        guard magic == ChronoArchiveWriter.archiveMagic else {
            throw ChronoArchiveError.invalidMagic(magic)
        }

        let count: Int = data.withUnsafeBytes { raw in
            Int(UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: data.count - 8, as: UInt32.self)))
        }
        let tableOffset = data.count - 8 - count * 16
        guard count >= 1, tableOffset >= 16 else {
            throw ChronoArchiveError.invalidAttachmentTable(count: count, tableOffset: tableOffset)
        }

        var parsed: [AttachmentEntry] = []
        parsed.reserveCapacity(count)
        try data.withUnsafeBytes { raw in
            for idx in 0..<count {
                let pos = tableOffset + idx * 16
                let offU64 = UInt64(littleEndian: raw.loadUnaligned(fromByteOffset: pos, as: UInt64.self))
                let szU64 = UInt64(littleEndian: raw.loadUnaligned(fromByteOffset: pos + 8, as: UInt64.self))
                let (endU64, overflow) = offU64.addingReportingOverflow(szU64)
                guard !overflow, offU64 >= 16, endU64 <= UInt64(tableOffset) else {
                    let clampedOff = Int(min(offU64, UInt64(Int.max)))
                    let clampedSz = Int(min(szU64, UInt64(Int.max)))
                    throw ChronoArchiveError.attachmentOutOfBounds(index: idx, offset: clampedOff, size: clampedSz)
                }
                parsed.append(AttachmentEntry(index: idx, offset: Int(offU64), size: Int(szU64)))
            }
        }

        self.data = data
        self.entries = parsed
    }

    /// Returns the raw payload slice for the attachment at `index`.
    public func attachmentData(at index: Int) throws -> Data {
        guard entries.indices.contains(index) else {
            throw ChronoArchiveError.attachmentOutOfBounds(index: index, offset: 0, size: 0)
        }
        let entry = entries[index]
        return data.subdata(in: entry.offset..<(entry.offset + entry.size))
    }

    /// Decodes the trailing `ChronoArchiveMetadata` JSON stored in the last attachment slot.
    public func decodeMetadata() throws -> ChronoArchiveMetadata {
        guard let last = entries.last else {
            throw ChronoArchiveError.invalidMetadataJSON("Archive has no attachments.")
        }
        let slice = data.subdata(in: last.offset..<(last.offset + last.size))
        do {
            return try JSONDecoder().decode(ChronoArchiveMetadata.self, from: slice)
        } catch {
            throw ChronoArchiveError.invalidMetadataJSON(error.localizedDescription)
        }
    }
}
