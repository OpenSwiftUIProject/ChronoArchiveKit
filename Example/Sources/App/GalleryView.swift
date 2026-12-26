import ChronoArchiveSamples
import SwiftUI

struct GalleryView: View {
    @Environment(WidgetLibrary.self) private var library

    var body: some View {
        @Bindable var library = library
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 28) {
                    ForEach(library.samples) { sample in
                        NavigationLink(value: sample.id) {
                            GalleryRow(
                                sample: sample,
                                isPublished: sample.id == library.publishedID,
                                isLiveActivity: sample.id == library.activeLiveActivityID
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
                .padding(20)
            }
            .navigationTitle("Widgets")
            .navigationDestination(for: ChronoSample.ID.self) { SampleDetailView(sampleID: $0) }
        }
        .alert(
            "Couldn’t Update the Widget",
            isPresented: Binding(
                get: { library.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? "")
        }
    }
}

private struct GalleryRow: View {
    let sample: ChronoSample
    let isPublished: Bool
    let isLiveActivity: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChronoPreviewView(document: sample.document, minimumAnimationInterval: 1 / 12)
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(sample.name)
                        .font(.headline)
                    Text(sample.technique)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isLiveActivity {
                    Label("Live Activity", systemImage: "waveform.path.ecg")
                        .font(.footnote)
                        .foregroundStyle(.tint)
                } else if isPublished {
                    Label("On Home Screen", systemImage: "checkmark")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 4)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
