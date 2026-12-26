import ChronoArchiveSamples
import Foundation
import Observation

/// The editable samples, plus which of them is on the Home Screen or active as a Live Activity.
@MainActor
@Observable
final class WidgetLibrary {
    private(set) var samples = ChronoSample.all(
        urlScheme: PublishedWidget.urlScheme,
        appIntent: String(describing: AddPushUpsIntent.self)
    )
    private(set) var publishedID: ChronoSample.ID?
    private(set) var activeLiveActivityID: ChronoSample.ID?
    var errorMessage: String?

    func sample(id: ChronoSample.ID) -> ChronoSample? {
        samples.first { $0.id == id }
    }

    /// Picks up changes made from the Home Screen or Live Activity while the app was in the background.
    func refresh() {
        perform {
            if let published = try PublishedWidget.load() {
                store(published)
                publishedID = published.id
            }
            activeLiveActivityID = PublishedLiveActivity.activeDocumentID
            if activeLiveActivityID != nil, let liveDoc = try PublishedLiveActivity.load() {
                store(liveDoc)
            }
        }
    }

    func publish(_ document: ChronoDocument) {
        perform {
            try PublishedWidget.save(document)
            publishedID = document.id
        }
    }

    func startLiveActivity(_ document: ChronoDocument) {
        Task {
            do {
                _ = try await PublishedLiveActivity.startOrUpdate(document)
                activeLiveActivityID = document.id
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func endLiveActivity() {
        Task {
            await PublishedLiveActivity.endAll()
            activeLiveActivityID = nil
        }
    }

    /// Saves an edited document, keeping variables that a widget or Live Activity changed while `original` was being edited.
    func save(_ edited: ChronoDocument, editedFrom original: ChronoDocument) {
        refresh()
        var document = edited
        for (key, value) in sample(id: edited.id)?.document.variables ?? [:]
        where edited.variables[key] == original.variables[key] {
            document.variables[key] = value
        }
        store(document)
        if document.id == publishedID {
            publish(document)
        }
        if document.id == activeLiveActivityID {
            startLiveActivity(document)
        }
    }

    /// Handles a tap from the Home Screen widget, Live Activity, deep link, or an in-app preview.
    func handle(_ url: URL) {
        if url.host == "live-activity",
           let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            let action = items.first(where: { $0.name == "action" })?.value ?? "start"
            if action == "end" {
                endLiveActivity()
                return
            }
            let targetID = items.first(where: { $0.name == "widgetId" })?.value ?? "now-playing"
            if let target = sample(id: targetID) {
                startLiveActivity(target.document)
            }
            return
        }

        guard let action = ChronoVariableAction(url: url), let id = action.documentID else { return }
        Task {
            do {
                var didApply = false
                if id == publishedID, let updated = try PublishedWidget.apply(action) {
                    store(updated)
                    didApply = true
                }
                if id == activeLiveActivityID, let updated = try await PublishedLiveActivity.apply(action) {
                    store(updated)
                    didApply = true
                }
                if !didApply, var document = sample(id: id)?.document {
                    action.apply(to: &document)
                    store(document)
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func store(_ document: ChronoDocument) {
        guard let index = samples.firstIndex(where: { $0.id == document.id }) else { return }
        samples[index].document = document
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
