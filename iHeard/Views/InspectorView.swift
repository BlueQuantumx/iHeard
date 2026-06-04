import SwiftUI
import AppKit

struct InspectorView: View {
    let recording: Recording?
    var onSaveMetadata: ((Recording, String?, String?, String?) -> Void)?

    @State private var editingTitle: String = ""
    @State private var editingArtist: String = ""
    @State private var editingAlbum: String = ""
    @State private var isEditing = false
    @State private var showSaveError = false
    @State private var saveErrorMessage = ""

    var body: some View {
        Group {
            if let recording {
                inspectorContent(recording)
            } else {
                placeholderView
            }
        }
        .frame(minWidth: 260, idealWidth: 300, maxWidth: 380)
        .onChange(of: recording?.id) { _, _ in
            resetEditFields()
        }
    }

    private var placeholderView: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(.quaternary)

            Text("Select a recording to view details")
                .font(.callout)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func inspectorContent(_ recording: Recording) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                metadataSection(recording)
                technicalInfoSection(recording)
                fileActionsSection(recording)
            }
            .padding(16)
        }
    }

    private func metadataSection(_ recording: Recording) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Metadata", systemImage: "info.circle")
                .font(.headline)
                .foregroundStyle(.secondary)

            VStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Title")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    TextField("Title", text: $editingTitle)
                        .textFieldStyle(.roundedBorder)
                        .font(.body)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Artist")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    TextField("Artist", text: $editingArtist)
                        .textFieldStyle(.roundedBorder)
                        .font(.body)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Album")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    TextField("Album", text: $editingAlbum)
                        .textFieldStyle(.roundedBorder)
                        .font(.body)
                }
            }

            HStack(spacing: 8) {
                Spacer()

                Button("Cancel") {
                    resetEditFields()
                }
                .keyboardShortcut(.escape)
                .disabled(!isEditing)

                Button("Save") {
                    saveMetadata(recording)
                }
                .keyboardShortcut(.return)
                .disabled(!isEditing)
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func technicalInfoSection(_ recording: Recording) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Technical Info", systemImage: "gearshape.2")
                .font(.headline)
                .foregroundStyle(.secondary)

            GroupBox {
                VStack(spacing: 8) {
                    infoRow(label: "Source App", value: recording.sourceAppName ?? "—")
                    Divider()
                    infoRow(label: "Duration", value: formatDuration(recording.duration))
                    Divider()
                    infoRow(label: "File Size", value: formatFileSize(recording.fileSize))
                    Divider()
                    infoRow(label: "Sample Rate", value: "\(Int(recording.sampleRate)) Hz")
                    Divider()
                    infoRow(label: "Channels", value: recording.channels > 1 ? "Stereo" : "Mono")
                    Divider()
                    infoRow(label: "Bit Depth", value: "\(recording.bitDepth)-bit")
                }
                .padding(8)
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func fileActionsSection(_ recording: Recording) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("File", systemImage: "folder")
                .font(.headline)
                .foregroundStyle(.secondary)

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text(recording.filePath)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                        .truncationMode(.middle)

                    HStack(spacing: 8) {
                        Button {
                            revealInFinder(recording)
                        } label: {
                            Label("Reveal in Finder", systemImage: "arrow.right.circle")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            copyPath(recording)
                        } label: {
                            Label("Copy Path", systemImage: "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(8)
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption)
                .foregroundStyle(.primary)
        }
    }

    private func resetEditFields() {
        editingTitle = recording?.title ?? ""
        editingArtist = recording?.artist ?? ""
        editingAlbum = recording?.album ?? ""
        isEditing = false
    }

    private func saveMetadata(_ recording: Recording) {
        let title = editingTitle.isEmpty ? nil : editingTitle
        let artist = editingArtist.isEmpty ? nil : editingArtist
        let album = editingAlbum.isEmpty ? nil : editingAlbum
        onSaveMetadata?(recording, title, artist, album)
        isEditing = false
    }

    private func revealInFinder(_ recording: Recording) {
        NSWorkspace.shared.selectFile(
            recording.filePath,
            inFileViewerRootedAtPath: ""
        )
    }

    private func copyPath(_ recording: Recording) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(recording.filePath, forType: .string)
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
