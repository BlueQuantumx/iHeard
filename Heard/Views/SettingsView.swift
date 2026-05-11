import SwiftUI
import SwiftData

struct SettingsView: View {
    @ObservedObject var viewModel: RecordingViewModel
    @State private var newLibraryName = ""
    @State private var showLibrarySheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                outputFolderSection
                librariesSection
                formatSection
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
    }

    private var outputFolderSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(.blue)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Output Folder")
                            .font(.headline)

                        if let dir = viewModel.outputDirectory {
                            Text(dir.path)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .truncationMode(.middle)
                        } else {
                            Text("No folder selected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button {
                        viewModel.selectOutputDirectory()
                    } label: {
                        Label(
                            viewModel.outputDirectory != nil ? "Change…" : "Choose…",
                            systemImage: "folder.badge.plus"
                        )
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .labelStyle(.titleOnly)
                }

                if viewModel.outputDirectory != nil {
                    Button("Open in Finder") {
                        if let dir = viewModel.outputDirectory {
                            NSWorkspace.shared.open(dir)
                        }
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
            .padding(8)
        }
        .padding(.horizontal)
    }

    private var librariesSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "books.vertical.fill")
                        .foregroundStyle(.indigo)
                        .font(.title3)

                    Text("Libraries")
                        .font(.headline)

                    Spacer()

                    Button {
                        newLibraryName = ""
                        showLibrarySheet = true
                    } label: {
                        Label("New Library", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .labelStyle(.titleOnly)
                }

                Divider()

                if viewModel.libraries.isEmpty {
                    Text("No libraries yet. Create one to get started.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(viewModel.libraries) { library in
                        libraryRow(library)
                    }
                }
            }
            .padding(8)
        }
        .padding(.horizontal)
        .sheet(isPresented: $showLibrarySheet) {
            libraryCreateSheet
        }
    }

    private func libraryRow(_ library: MusicLibrary) -> some View {
        HStack(spacing: 8) {
            Image(systemName: library.id == viewModel.currentLibrary?.id
                  ? "checkmark.circle.fill"
                  : "circle")
                .foregroundStyle(library.id == viewModel.currentLibrary?.id ? Color.blue : Color.secondary.opacity(0.3))
                .font(.body)

            VStack(alignment: .leading, spacing: 1) {
                Text(library.name)
                    .font(.body)
                if let dir = viewModel.outputDirectory {
                    Text(dir.appendingPathComponent(library.folderName).path)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer()

            if library.id != viewModel.currentLibrary?.id {
                Button("Select") {
                    viewModel.selectLibrary(library)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button {
                viewModel.deleteLibrary(library)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .controlSize(.small)
            .help("Delete library")
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.selectLibrary(library)
        }
    }

    private var libraryCreateSheet: some View {
        VStack(spacing: 20) {
            Text("New Library")
                .font(.headline)

            TextField("Library name", text: $newLibraryName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)

            HStack(spacing: 12) {
                Button("Cancel") {
                    showLibrarySheet = false
                }
                .keyboardShortcut(.escape)

                Button("Create") {
                    let name = newLibraryName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !name.isEmpty {
                        viewModel.createLibrary(name: name)
                        showLibrarySheet = false
                    }
                }
                .keyboardShortcut(.return)
                .disabled(newLibraryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(30)
        .frame(width: 320)
    }

    private var formatSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 4) {
                Label("File Format", systemImage: "doc.badge.gearshape")
                    .font(.headline)
                Text("Recordings are saved as Apple Lossless (.m4a) audio files.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal)
    }
}
