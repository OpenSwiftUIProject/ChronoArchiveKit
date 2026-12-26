import ChronoArchiveSamples
import SwiftUI

struct SampleDetailView: View {
    let sampleID: ChronoSample.ID

    @Environment(WidgetLibrary.self) private var library
    @State private var family: ChronoWidgetFamily = .systemMedium
    @State private var isEditing = false

    var body: some View {
        if let sample = library.sample(id: sampleID) {
            List {
                Section {
                    preview(sample.document)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section {
                    if sample.id == library.publishedID {
                        Label("On Home Screen", systemImage: "checkmark")
                            .foregroundStyle(.secondary)
                    } else {
                        Button("Use as Home Screen Widget") {
                            library.publish(sample.document)
                        }
                    }
                    Button("Edit JSON") { isEditing = true }
                } footer: {
                    Text("Add “Published Widget” from the Home Screen’s widget gallery to see it there.")
                }
                Section(sample.technique) {
                    Text(sample.summary)
                }
                ArchiveSection(document: sample.document, family: family)
            }
            .navigationTitle(sample.name)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isEditing) {
                DocumentEditor(document: sample.document) { library.update($0) }
            }
        }
    }

    private func preview(_ document: ChronoDocument) -> some View {
        VStack(spacing: 16) {
            ChronoPreviewView(document: document, family: family) { library.handle($0) }
                .frame(maxWidth: family.defaultPointSize.width)
                .frame(height: 170)
            Picker("Size", selection: $family) {
                Text("Small").tag(ChronoWidgetFamily.systemSmall)
                Text("Medium").tag(ChronoWidgetFamily.systemMedium)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 220)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// Compiles the document as the extension would and reports the result.
private struct ArchiveSection: View {
    let document: ChronoDocument
    let family: ChronoWidgetFamily

    @State private var result: Result<ChronoArchiveCompiler.CompileReport, any Error>?

    private struct Input: Equatable {
        var document: ChronoDocument
        var family: ChronoWidgetFamily
    }

    var body: some View {
        Section("Compiled archive") {
            switch result {
            case .success(let report):
                LabeledContent("Size", value: Int64(report.archiveData.count), format: .byteCount(style: .file))
                LabeledContent("States", value: report.stateCount, format: .number)
                LabeledContent("Attachments", value: report.uniqueAttachmentCount, format: .number)
            case .failure(let error):
                Text(error.localizedDescription)
                    .foregroundStyle(.red)
            case nil:
                ProgressView()
            }
        }
        .task(id: Input(document: document, family: family)) {
            let document = document
            let family = family
            result = await Task.detached {
                Result {
                    try ChronoArchiveCompiler.compile(
                        document: document,
                        request: .init(targetSize: family.defaultPointSize, family: family)
                    )
                }
            }.value
        }
    }
}
