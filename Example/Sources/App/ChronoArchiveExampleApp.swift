import ChronoArchiveKit
import SwiftUI
import WidgetKit

@main
struct ChronoArchiveExampleApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var activeDocument: ChronoDocument = ExampleSharedStore.load(forKind: ExampleWidgetSlot.active.rawValue)
    @State private var selectedFamily: ChronoWidgetFamily = .systemMedium
    @State private var showingJSONEditor = false
    @State private var jsonDraft = ""
    @State private var draftSource: ChronoDocument?
    @State private var statusBanner: String?

    private let presets = ChronoFXPresets.allPresets()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        livePreviewSection
                        presetsSection
                    }
                    .padding(16)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle("ChronoArchiveKit")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Edit JSON") {
                            draftSource = activeDocument
                            let enc = JSONEncoder()
                            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                            jsonDraft = (try? enc.encode(activeDocument)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                            showingJSONEditor = true
                        }
                    }
                }
                .sheet(isPresented: $showingJSONEditor) {
                    jsonEditorSheet
                }
                .onChange(of: scenePhase) {
                    if scenePhase == .active {
                        activeDocument = ExampleSharedStore.load(forKind: ExampleWidgetSlot.active.rawValue)
                    }
                }
                .onOpenURL { url in
                    if let updated = ExampleSharedStore.handleActionURL(url) {
                        activeDocument = updated
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
            }
        }
    }

    private var livePreviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeDocument.title)
                        .font(.headline)
                    Text(activeDocument.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Family", selection: $selectedFamily) {
                    Text("Medium").tag(ChronoWidgetFamily.systemMedium)
                    Text("Small").tag(ChronoWidgetFamily.systemSmall)
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
            }

            HStack {
                Spacer(minLength: 0)
                ChronoPreviewView(
                    document: activeDocument,
                    family: selectedFamily,
                    colorSchemeOverride: .dark
                ) { url in
                    if let updated = ExampleSharedStore.handleActionURL(url) {
                        activeDocument = updated
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
                .frame(maxWidth: selectedFamily == .systemSmall ? 168 : 338)
                .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
                Spacer(minLength: 0)
            }

            if let statusBanner {
                Text(statusBanner)
                    .font(.caption.monospaced())
                    .foregroundStyle(.teal)
            }

            HStack(spacing: 10) {
                Button {
                    syncToSlot(.active, mergingChangesSince: activeDocument)
                } label: {
                    Label("Sync Active Widget", systemImage: "bolt.fill")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color.teal, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    syncToSlot(.slot1)
                } label: {
                    Label("Pin to Slot 1", systemImage: "pin.fill")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Archive FX Presets")
                .font(.headline)

            ForEach(presets) { preset in
                Button {
                    syncToSlot(.active, document: preset.document)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(preset.badge)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.15), in: Capsule())
                                .foregroundStyle(.teal)
                            Text(preset.operatorSummary)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Text(preset.document.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text(preset.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var jsonEditorSheet: some View {
        NavigationStack {
            TextEditor(text: $jsonDraft)
                .font(.system(.caption, design: .monospaced))
                .padding(12)
                .navigationTitle("ChronoDocument JSON")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingJSONEditor = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Compile & Sync") {
                            if let data = jsonDraft.data(using: .utf8),
                               let decoded = try? JSONDecoder().decode(ChronoDocument.self, from: data),
                               syncToSlot(.active, document: decoded, mergingChangesSince: draftSource) {
                                showingJSONEditor = false
                            }
                        }
                        .fontWeight(.semibold)
                    }
                }
        }
    }

    @discardableResult
    private func syncToSlot(
        _ slot: ExampleWidgetSlot,
        document: ChronoDocument? = nil,
        mergingChangesSince original: ChronoDocument? = nil
    ) -> Bool {
        do {
            let saved = try ExampleSharedStore.save(document ?? activeDocument, for: slot, mergingChangesSince: original)
            if slot == .active { activeDocument = saved }
            let report = try ChronoArchiveCompiler.compile(document: saved)
            let kb = Double(report.archiveData.count) / 1024.0
            statusBanner = String(
                format: "Compiled 0xD1561A71 · %.1f KB · %d states · %d hotspots -> %@",
                kb,
                report.stateCount,
                report.interactiveHotspotCount,
                slot.displayName
            )
            WidgetCenter.shared.reloadAllTimelines()
            return true
        } catch {
            statusBanner = "Error: \(error.localizedDescription)"
            return false
        }
    }
}
