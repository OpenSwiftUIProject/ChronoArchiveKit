import ChronoArchiveKit
import Foundation

/// The bytes shown in the sample's summary are also the bytes exported for inspection.
struct CompiledArchive: Sendable {
    let data: Data
    let stateCount: Int
    let attachmentCount: Int
    let fileExtension: String
    private let name: String

    /// Both Live Activity previews share a single multi-surface archive.
    init(document: ChronoDocument, family: ChronoWidgetFamily?) throws {
        let id = document.id.replacingOccurrences(of: "/", with: "-")
        if let family {
            let size = family.defaultPointSize
            let report = try ChronoArchiveCompiler.compile(
                document: document,
                request: .init(targetSize: size, family: family, widgetKind: document.id)
            )
            data = report.archiveData
            stateCount = report.stateCount
            attachmentCount = report.uniqueAttachmentCount
            fileExtension = "chrono-timeline"
            name = "\(family)--\(id)--\(Int(size.width))w-\(Int(size.height))h"
        } else {
            let report = try ChronoArchiveCompiler.compileLiveActivity(document: document)
            data = report.archiveData
            stateCount = report.stateCount
            attachmentCount = report.uniqueAttachmentCount
            fileExtension = "activity-archive"
            name = "Live-\(id)"
        }
    }

    func export() throws -> URL {
        let directory = URL.documentsDirectory.appending(path: "ChronoExplorer")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(component: name).appendingPathExtension(fileExtension)
        try data.write(to: url, options: .atomic)
        return url
    }
}
