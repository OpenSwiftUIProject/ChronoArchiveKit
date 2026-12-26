@_exported import ChronoArchiveCore
@_exported import ChronoArchiveKit
import ChronoArchiveExtensionObjC
import CoreGraphics
import Foundation
import os

// MARK: - ChronoExtensionRequestContext

/// Context passed to a Widget Extension archive provider during timeline or placeholder archival.
public struct ChronoExtensionRequestContext: Sendable {
    /// Raw template `.chrono-timeline` bytes emitted by the lightweight shell widget.
    public let templateArchiveData: Data
    /// Parsed size, family, `CHSWidget.kind`, environment permutations, and auxiliary plist from the shell archive.
    public let template: ChronoExtractedTemplate
    /// Whether `chronod` requested a placeholder archive.
    public let isPlaceholder: Bool
    /// Whether `chronod` requested a Widget Gallery preview archive.
    public let isPreview: Bool

    public var widgetKind: String? { template.widgetKind }
    public var targetSize: CGSize { template.size }
    public var family: ChronoWidgetFamily { template.family }

    public init(
        templateArchiveData: Data,
        template: ChronoExtractedTemplate,
        isPlaceholder: Bool,
        isPreview: Bool
    ) {
        self.templateArchiveData = templateArchiveData
        self.template = template
        self.isPlaceholder = isPlaceholder
        self.isPreview = isPreview
    }
}

// MARK: - ChronoLiveActivityRequestContext

/// Context passed to a Widget Extension Live Activity archive provider when `chronod` requests an `.activity-archive`.
public struct ChronoLiveActivityRequestContext: Sendable {
    /// Raw template `.activity-archive` bytes emitted by the lightweight shell `ActivityConfiguration`.
    public let templateArchiveData: Data
    /// Parsed `CompositeViewStates` metadata, activity identifiers, environment permutations, surface sizes, and seeded App Intents.
    public let template: ChronoExtractedLiveActivityTemplate

    public var activityID: String? { template.activityID }
    public var payloadID: String { template.payloadID }
    public var isAlerting: Bool { template.isAlerting }
    public var isChatty: Bool { template.isChatty }
    public var hasDynamicIsland: Bool { template.hasDynamicIsland }

    public init(
        templateArchiveData: Data,
        template: ChronoExtractedLiveActivityTemplate
    ) {
        self.templateArchiveData = templateArchiveData
        self.template = template
    }
}

// MARK: - ChronoArchiveExtensionRuntime

/// Opt-in Widget Extension bridge that replaces lightweight `Color.clear` shell archives with
/// compiled `0xD1561A71` `.chrono-timeline` payloads before `chronod` finalizes the file descriptor promise.
///
/// Call `ChronoArchiveExtensionRuntime.installDocumentProvider` (or `installRawArchiveProvider`) from your
/// `WidgetBundle.init()` or `Widget.init()`. No runtime hooks are installed unless explicitly called.
public enum ChronoArchiveExtensionRuntime {
    private static let logger = Logger(
        subsystem: "org.openswiftuiproject.openswiftui.chronoarchivekit",
        category: "ExtensionRuntime"
    )

    /// Installs a provider closure that returns a declarative `ChronoDocument` for each timeline/placeholder request.
    /// Returning `nil` leaves the shell widget's archive untouched for that request.
    @discardableResult
    public static func installDocumentProvider(
        _ provider: @escaping @Sendable (ChronoExtensionRequestContext) -> ChronoDocument?
    ) -> Bool {
        installRawArchiveProvider { context in
            guard let document = provider(context) else {
                return nil
            }
            let compileRequest = ChronoArchiveCompiler.CompileRequest.matching(
                template: context.template,
                baseDate: Date(),
                isPlaceholder: context.isPlaceholder
            )
            let report = try ChronoArchiveCompiler.compile(
                document: document,
                request: compileRequest
            )
            if report.unmatchedAppIntentCount > 0 {
                logger.warning("\(report.unmatchedAppIntentCount) button(s) in \(document.id, privacy: .public) name an App Intent the shell widget does not seed, so they open their URL instead.")
            }
            return report.archiveData
        }
    }

    /// Installs a low-level provider closure that returns pre-compiled or custom-built `0xD1561A71` `.chrono-timeline` bytes.
    /// Useful when streaming pre-built archives from disk/server or constructing custom `DisplayListArchiveBuilder` trees.
    @discardableResult
    public static func installRawArchiveProvider(
        _ provider: @escaping @Sendable (ChronoExtensionRequestContext) throws -> Data?
    ) -> Bool {
        CAKInstallArchiveTransformHandler { templateData, isPlaceholder, isPreview in
            guard let extracted = ChronoTemplateExtractor.extract(from: templateData) else {
                return nil
            }
            let context = ChronoExtensionRequestContext(
                templateArchiveData: templateData,
                template: extracted,
                isPlaceholder: isPlaceholder,
                isPreview: isPreview
            )
            do {
                guard let customArchive = try provider(context) else {
                    return nil
                }
                _ = try ChronoArchiveReader(data: customArchive)
                return customArchive
            } catch {
                logger.error("Archive provider failed for \(extracted.widgetKind ?? "unknown", privacy: .public): \(String(describing: error), privacy: .public)")
                return nil
            }
        }
    }

    /// Disables custom archive transformation and passes future requests directly through the default system archiver.
    public static func uninstall() {
        _ = CAKInstallArchiveTransformHandler(nil)
        _ = CAKInstallActivityArchiveTransformHandler(nil)
    }

    /// Installs a Live Activity provider closure returning a declarative `ChronoDocument` for each `.activity-archive` request.
    /// Returning `nil` leaves the shell `ActivityConfiguration`'s archive untouched for that request.
    @discardableResult
    public static func installLiveActivityProvider(
        _ provider: @escaping @Sendable (ChronoLiveActivityRequestContext) -> ChronoDocument?
    ) -> Bool {
        installRawLiveActivityArchiveProvider { context in
            guard let document = provider(context) else {
                return nil
            }
            let request = ChronoArchiveCompiler.LiveActivityCompileRequest.matching(
                template: context.template,
                document: document
            )
            let report = try ChronoArchiveCompiler.compileLiveActivity(
                document: document,
                request: request
            )
            if report.unmatchedAppIntentCount > 0 {
                logger.warning("\(report.unmatchedAppIntentCount) button(s) in Live Activity \(document.id, privacy: .public) name an App Intent the shell configuration does not seed, so they open their URL instead.")
            }
            return report.archiveData
        }
    }

    /// Installs a low-level Live Activity provider closure returning pre-compiled or custom-built `0xD1561A71` `.activity-archive` bytes.
    @discardableResult
    public static func installRawLiveActivityArchiveProvider(
        _ provider: @escaping @Sendable (ChronoLiveActivityRequestContext) throws -> Data?
    ) -> Bool {
        CAKInstallActivityArchiveTransformHandler { templateData in
            guard let extracted = ChronoLiveActivityTemplateExtractor.extract(from: templateData) else {
                return nil
            }
            let context = ChronoLiveActivityRequestContext(
                templateArchiveData: templateData,
                template: extracted
            )
            do {
                guard let customArchive = try provider(context) else {
                    return nil
                }
                _ = try ChronoArchiveReader(data: customArchive)
                return customArchive
            } catch {
                logger.error("Live Activity archive provider failed for \(extracted.activityID ?? extracted.payloadID, privacy: .public): \(String(describing: error), privacy: .public)")
                return nil
            }
        }
    }

    /// Disables custom Live Activity archive transformation without removing any installed Home Screen widget provider.
    public static func uninstallLiveActivityProvider() {
        _ = CAKInstallActivityArchiveTransformHandler(nil)
    }

    /// Indicates whether the extension XPC archive session hooks are attached in the current process.
    public static var isInstalled: Bool {
        CAKIsArchiveTransformInstalled()
    }

    /// Indicates whether the Live Activity XPC archive session hook is attached in the current process.
    public static var isLiveActivityInstalled: Bool {
        CAKIsActivityArchiveTransformInstalled()
    }

    /// Indicates whether an active document/archive transform provider closure is currently registered.
    public static var hasActiveProvider: Bool {
        CAKHasActiveArchiveTransformHandler()
    }

    /// Indicates whether an active Live Activity document/archive transform provider closure is currently registered.
    public static var hasActiveLiveActivityProvider: Bool {
        CAKHasActiveActivityArchiveTransformHandler()
    }
}
