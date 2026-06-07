import SwiftData
import SwiftUI

struct RecordingsList: View {
    @ObservedObject var libraryVM: LibraryViewModel
    @ObservedObject var recordingStore: RecordingStore
    @Binding var selectedRecording: Recording?

    @Query(sort: \Recording.startedAt, order: .reverse) private var allRecordings: [Recording]
    @Environment(\.modelContext) private var modelContext
    @State private var selection: Set<Recording.ID> = []
    @State private var libraryFilter: String?

    private var recordings: [Recording] {
        let confirmed = allRecordings.filter { $0.isComplete }
        if let filter = libraryFilter {
            return confirmed.filter { $0.libraryIdentifier == filter }
        }
        return confirmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if recordings.isEmpty {
                emptyState
            } else {
                Table(recordings, selection: $selection) {
                    TableColumn("Title") { recording in
                        let exists = fileExists(recording)
                        HStack(spacing: 10) {
                            Image(systemName: exists ? "music.note" : "music.note.slash")
                                .foregroundColor(exists ? .secondary : .red)
                                .font(.callout)
                                .frame(width: 20)

                            VStack(alignment: .leading, spacing: 1) {
                                if let title = recording.title {
                                    Text(title)
                                        .font(.body)
                                        .lineLimit(1)
                                } else {
                                    Text(recording.fileName)
                                        .font(.body)
                                        .lineLimit(1)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    TableColumn("Artist") { recording in
                        if let artist = recording.artist {
                            Text(artist)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    TableColumn("Album") { recording in
                        if let album = recording.album {
                            Text(album)
                                .font(.callout)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    .width(ideal: 100)

                    TableColumn("Source") { recording in
                        if let source = recording.sourceAppName {
                            Text(source)
                                .font(.callout)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .width(ideal: 80)

                    TableColumn("Library") { recording in
                        if let lib = recording.libraryIdentifier,
                            let library = libraryVM.libraries.first(where: { $0.id.uuidString == lib })
                        {
                            Text(library.name)
                                .font(.callout)
                                .foregroundStyle(.tertiary)
                        } else if let lib = recording.libraryIdentifier {
                            Text(lib)
                                .font(.callout)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .width(ideal: 80)

                    TableColumn("Duration") { recording in
                        Text(formatDuration(recording.duration))
                            .font(.callout)
                            .monospacedDigit()
                    }
                    .width(ideal: 60)

                    TableColumn("Size") { recording in
                        Text(formatFileSize(recording.fileSize))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .width(ideal: 60)
                }
                .tableStyle(.inset)
                .alternatingRowBackgrounds()
                .contextMenu(forSelectionType: Recording.ID.self) { items in
                    Button {
                        revealSelectedInFinder()
                    } label: {
                        Label("Reveal in Finder", systemImage: "arrow.right.circle")
                    }
                    Divider()
                    Button("Copy File Path") {
                        copySelectedFilePath()
                    }
                    Divider()
                    Button(role: .destructive) {
                        deleteSelected()
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .onDeleteCommand {
                    deleteSelected()
                }
                .onChange(of: selection) { _, newValue in
                    updateInspectorSelection(newValue)
                }
            }
        }
        .frame(minHeight: 200)
        .onAppear {
            syncFilesOnDisk()
        }
    }

    private var header: some View {
        HStack {
            Label("Recordings", systemImage: "music.note.list")
                .font(.title2)
                .fontWeight(.semibold)

            Spacer()

            libraryFilterPicker

            HStack(spacing: 12) {
                Text("\(recordings.count) \(recordings.count == 1 ? "recording" : "recordings")")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Button {
                    syncFilesOnDisk()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.callout)
                }
                .buttonStyle(.plain)
                .help("Sync with disk")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private var libraryFilterPicker: some View {
        Picker("Library", selection: $libraryFilter) {
            Text("All Libraries").tag(nil as String?)
            Divider()
            ForEach(libraryVM.libraries, id: \.id) { library in
                Text(library.name).tag(library.id.uuidString as String?)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .controlSize(.small)
        .frame(width: 160)
        .help("Filter by library")
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No Recordings Yet",
            systemImage: "music.note.list",
            description: Text("Captured audio will appear here.")
        )
    }

    private func updateInspectorSelection(_ newSelection: Set<Recording.ID>) {
        guard let id = newSelection.first,
            let recording = recordings.first(where: { $0.id == id })
        else {
            selectedRecording = nil
            return
        }
        selectedRecording = recording
    }

    private func fileExists(_ recording: Recording) -> Bool {
        FileManager.default.fileExists(atPath: recording.filePath)
    }

    private func syncFilesOnDisk() {
        var hasChanges = false

        for recording in allRecordings {
            if !FileManager.default.fileExists(atPath: recording.filePath) {
                modelContext.delete(recording)
                hasChanges = true
            }
        }

        if hasChanges {
            try? modelContext.save()
        }
    }

    private func revealSelectedInFinder() {
        guard let id = selection.first,
            let recording = recordings.first(where: { $0.id == id })
        else { return }
        NSWorkspace.shared.selectFile(
            recording.filePath,
            inFileViewerRootedAtPath: ""
        )
    }

    private func copySelectedFilePath() {
        guard let id = selection.first,
            let recording = recordings.first(where: { $0.id == id })
        else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(recording.filePath, forType: .string)
    }

    private func deleteSelected() {
        for id in selection {
            guard let recording = recordings.first(where: { $0.id == id }) else { continue }
            let fileURL = URL(fileURLWithPath: recording.filePath)
            try? FileManager.default.removeItem(at: fileURL)
            modelContext.delete(recording)
            if selectedRecording?.id == id {
                selectedRecording = nil
            }
        }
        try? modelContext.save()
        selection.removeAll()
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private func formatFileSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
