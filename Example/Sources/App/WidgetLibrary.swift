import ChronoArchiveSamples
import Foundation
import Observation
import WidgetKit

/// The editable samples, plus which of them is on the Home Screen.
@MainActor
@Observable
final class WidgetLibrary {
    private(set) var samples: [ChronoSample]
    private(set) var publishedID: ChronoSample.ID?
    var errorMessage: String?

    init() {
        samples = ChronoSample.all(urlScheme: PublishedWidget.urlScheme)
        do {
            guard let published = try PublishedWidget.load() else { return }
            update(published)
            publishedID = published.id
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sample(id: ChronoSample.ID) -> ChronoSample? {
        samples.first { $0.id == id }
    }

    func publish(_ document: ChronoDocument) {
        do {
            try PublishedWidget.save(document)
            publishedID = document.id
            WidgetCenter.shared.reloadTimelines(ofKind: PublishedWidget.kind)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Replaces the document, and refreshes the Home Screen when it is the published one.
    func update(_ document: ChronoDocument) {
        guard let index = samples.firstIndex(where: { $0.id == document.id }) else { return }
        samples[index].document = document
        if document.id == publishedID {
            publish(document)
        }
    }

    /// Handles a tap from the Home Screen widget or an in-app preview.
    func handle(_ url: URL) {
        guard let action = ChronoVariableAction(url: url),
              let id = action.documentID,
              var document = sample(id: id)?.document
        else { return }
        action.apply(to: &document)
        update(document)
    }
}
