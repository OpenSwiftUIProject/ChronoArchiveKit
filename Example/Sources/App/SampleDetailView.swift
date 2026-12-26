import ChronoArchiveSamples
import SwiftUI

struct SampleDetailView: View {
    enum PreviewSurface: String, CaseIterable, Identifiable {
        case small = "Small"
        case medium = "Medium"
        case lockScreen = "Lock Screen"
        case island = "Island"

        var id: Self { self }
    }

    let sampleID: ChronoSample.ID

    @Environment(WidgetLibrary.self) private var library
    @State private var surface: PreviewSurface = .medium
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

                    if sample.id == library.activeLiveActivityID {
                        Button("Update Live Activity") {
                            library.startLiveActivity(sample.document)
                        }
                        Button("End Live Activity", role: .destructive) {
                            library.endLiveActivity()
                        }
                    } else {
                        Button("Start Live Activity") {
                            library.startLiveActivity(sample.document)
                        }
                    }

                    Button("Edit JSON") { isEditing = true }
                } footer: {
                    Text("Add “Published Widget” to the Home Screen, or start a Live Activity and swipe Home / lock the device to see it in the Dynamic Island and Lock Screen.")
                }
                Section(sample.technique) {
                    Text(sample.summary)
                }
                ArchiveSection(document: sample.document, surface: surface)
            }
            .navigationTitle(sample.name)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isEditing) {
                DocumentEditor(document: sample.document) { library.save($0, editedFrom: $1) }
            }
        }
    }

    private func preview(_ document: ChronoDocument) -> some View {
        VStack(spacing: 14) {
            switch surface {
            case .small:
                ChronoPreviewView(document: document, family: .systemSmall) { library.handle($0) }
                    .frame(maxWidth: ChronoWidgetFamily.systemSmall.defaultPointSize.width)
                    .frame(height: 170)
            case .medium:
                ChronoPreviewView(document: document, family: .systemMedium) { library.handle($0) }
                    .frame(maxWidth: ChronoWidgetFamily.systemMedium.defaultPointSize.width)
                    .frame(height: 170)
            case .lockScreen:
                ChronoPreviewView(document: document, liveActivitySurface: .lockScreenBanner) { library.handle($0) }
                    .frame(maxWidth: document.preferredPointSize(for: .lockScreenBanner).width)
                    .frame(height: 160)
            case .island:
                VStack(spacing: 10) {
                    ChronoDynamicIslandCompactPreviewView(document: document)
                    ChronoPreviewView(document: document, liveActivitySurface: .dynamicIslandExpanded) { library.handle($0) }
                        .frame(maxWidth: document.preferredPointSize(for: .dynamicIslandExpanded).width)
                        .frame(height: 152)
                }
            }

            Picker("Surface", selection: $surface) {
                ForEach(PreviewSurface.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// Compiles the document as the extension would and reports the result.
private struct ArchiveSection: View {
    let document: ChronoDocument
    let surface: SampleDetailView.PreviewSurface

    private struct Summary: Sendable {
        var byteCount: Int
        var stateCount: Int
        var attachmentCount: Int
        var kindLabel: String
    }

    @State private var result: Result<Summary, any Error>?

    private struct Input: Equatable {
        var document: ChronoDocument
        var surface: SampleDetailView.PreviewSurface
    }

    var body: some View {
        Section("Compiled archive") {
            switch result {
            case .success(let summary):
                LabeledContent("Format", value: summary.kindLabel)
                LabeledContent("Size", value: Int64(summary.byteCount), format: .byteCount(style: .file))
                LabeledContent("States", value: summary.stateCount, format: .number)
                LabeledContent("Attachments", value: summary.attachmentCount, format: .number)
            case .failure(let error):
                Text(error.localizedDescription)
                    .foregroundStyle(.red)
            case nil:
                ProgressView()
            }
        }
        .task(id: Input(document: document, surface: surface)) {
            let document = document
            let surface = surface
            result = await Task.detached {
                Result {
                    switch surface {
                    case .small, .medium:
                        let family: ChronoWidgetFamily = (surface == .small) ? .systemSmall : .systemMedium
                        let report = try ChronoArchiveCompiler.compile(
                            document: document,
                            request: .init(targetSize: family.defaultPointSize, family: family)
                        )
                        return Summary(
                            byteCount: report.archiveData.count,
                            stateCount: report.stateCount,
                            attachmentCount: report.uniqueAttachmentCount,
                            kindLabel: ".chrono-timeline"
                        )
                    case .lockScreen, .island:
                        let report = try ChronoArchiveCompiler.compileLiveActivity(document: document)
                        return Summary(
                            byteCount: report.archiveData.count,
                            stateCount: report.stateCount,
                            attachmentCount: report.uniqueAttachmentCount,
                            kindLabel: ".activity-archive"
                        )
                    }
                }
            }.value
        }
    }
}
