import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct RecordingsList: View {
    @Query(sort: \Recording.startedAt, order: .reverse) private var recordings: [Recording]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Recordings")
                    .font(.headline)
                Spacer()
                Text("\(recordings.count) files")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            if recordings.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(recordings) { recording in
                        RecordingRow(recording: recording)
                            .contextMenu {
                                Button("Reveal in Finder") {
                                    NSWorkspace.shared.selectFile(
                                        recording.filePath,
                                        inFileViewerRootedAtPath: ""
                                    )
                                }
                                Divider()
                                Button("Delete", role: .destructive) {
                                    deleteRecording(recording)
                                }
                            }
                    }
                    .onDelete(perform: deleteRecordings)
                }
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
            Text("No recordings yet")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private func deleteRecording(_ recording: Recording) {
        let fileURL = URL(fileURLWithPath: recording.filePath)
        try? FileManager.default.removeItem(at: fileURL)
        modelContext.delete(recording)
        try? modelContext.save()
    }

    private func deleteRecordings(offsets: IndexSet) {
        for index in offsets {
            let recording = recordings[index]
            deleteRecording(recording)
        }
    }
}

struct RecordingRow: View {
    let recording: Recording

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .foregroundStyle(.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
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

                HStack(spacing: 8) {
                    if let artist = recording.artist {
                        Text(artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if let source = recording.sourceAppName {
                        Text("via \(source)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(formatDuration(recording.duration))
                    .font(.caption)
                    Text(formatFileSize(recording.fileSize))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .onTapGesture {
            NSWorkspace.shared.open(URL(fileURLWithPath: recording.filePath))
        }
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
