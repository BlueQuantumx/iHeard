import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var libraryVM = LibraryViewModel()

    var body: some View {
        TabView {
            LibrariesSettingsView(libraryVM: libraryVM)
                .tabItem {
                    Label("Libraries", systemImage: "books.vertical")
                }

            aboutTab
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 450, height: 320)
        .onAppear {
            libraryVM.setup(with: modelContext)
        }
    }

    private var librariesTab: some View {
        LibrariesSettingsView(libraryVM: libraryVM)
    }

    private var aboutTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Label("iHeard", systemImage: "waveform")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text("Version 1.0")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 4) {
                    Label("File Format", systemImage: "doc.badge.gearshape")
                        .font(.headline)
                    Text("Recordings are saved as Apple Lossless (.m4a) audio files.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider()
                        .padding(.vertical, 4)

                    Text("Sample Rate: 44,100 Hz")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Channels: Stereo (2)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Bit Depth: 16-bit")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }
}

struct LibrariesSettingsView: View {
    @ObservedObject var libraryVM: LibraryViewModel
    @State private var newLibraryName = ""
    @State private var showLibrarySheet = false

    var body: some View {
        ScrollView {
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

                if libraryVM.libraries.isEmpty {
                    Text("No libraries yet. Create one to get started.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(libraryVM.libraries) { library in
                        libraryRow(library)
                    }
                }
            }
            .padding()
        }
        .sheet(isPresented: $showLibrarySheet) {
            libraryCreateSheet
        }
    }

    private func libraryRow(_ library: MusicLibrary) -> some View {
        HStack(spacing: 8) {
            Image(
                systemName: library.id == libraryVM.currentLibrary?.id
                    ? "checkmark.circle.fill"
                    : "circle"
            )
            .foregroundStyle(
                library.id == libraryVM.currentLibrary?.id
                    ? Color.accentColor : Color.secondary.opacity(0.3)
            )
            .font(.body)

            VStack(alignment: .leading, spacing: 1) {
                Text(library.name)
                    .font(.body)
                Text(library.displayPath)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            if library.id != libraryVM.currentLibrary?.id {
                Button("Select") {
                    libraryVM.selectLibrary(library)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } else {
                Text("Active")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
            }

            Button("Change Directory") {
                libraryVM.changeLibraryDirectory(library)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button(role: .destructive) {
                libraryVM.deleteLibrary(library)
            } label: {
                Label("Delete", systemImage: "trash")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.plain)
            .controlSize(.small)
            .help("Delete Library")
        }
        .padding(.vertical, 4)
    }

    private var libraryCreateSheet: some View {
        VStack(spacing: 20) {
            Text("New Library")
                .font(.headline)

            TextField("Library Name", text: $newLibraryName)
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
                        libraryVM.createLibrary(name: name)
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
}
