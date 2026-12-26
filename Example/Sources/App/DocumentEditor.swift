import ChronoArchiveKit
import SwiftUI

/// Edits a document as JSON, and only saves text that decodes to a widget with content.
struct DocumentEditor: View {
    let document: ChronoDocument
    let onSave: (ChronoDocument) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(.footnote, design: .monospaced))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.horizontal, 12)
                .safeAreaInset(edge: .bottom) {
                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(.bar)
                    }
                }
                .navigationTitle("Edit JSON")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: save)
                    }
                }
                .onChange(of: text) { errorMessage = nil }
                .task { text = Self.json(for: document) }
        }
    }

    private func save() {
        do {
            var edited = try JSONDecoder().decode(ChronoDocument.self, from: Data(text.utf8))
            guard edited.entries.contains(where: { !$0.nodes.isEmpty }) else {
                errorMessage = "The document has no nodes, so the widget would be empty."
                return
            }
            // The library looks documents up by id, so an edit can't change it.
            edited.id = document.id
            onSave(edited)
            dismiss()
        } catch {
            errorMessage = Self.describe(error)
        }
    }

    private static func json(for document: ChronoDocument) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(document)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private static func describe(_ error: any Error) -> String {
        guard case DecodingError.dataCorrupted(let context) = error else {
            return error.localizedDescription
        }
        let detail = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
        return detail ?? context.debugDescription
    }
}
