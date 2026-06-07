import SwiftUI

struct MonitoringToolbarButton: View {
    @ObservedObject var monitoringVM: MonitoringViewModel
    @ObservedObject var libraryVM: LibraryViewModel

    var body: some View {
        Group {
            if monitoringVM.isMonitoring {
                Button {
                    monitoringVM.stopRecording()
                } label: {
                    Label("Stop", systemImage: "stop.circle.fill")
                }
                .tint(.red)
                .help("Stop monitoring")
            } else {
                Button {
                    monitoringVM.startMonitoring()
                } label: {
                    Label("Monitor", systemImage: "record.circle")
                }
                .disabled(!libraryVM.isSetupComplete)
                .help(libraryVM.isSetupComplete ? "Start monitoring audio" : "Create a library first")
            }
        }
        .buttonStyle(.glassProminent)
    }
}

struct LibraryToolbarPicker: View {
    @ObservedObject var libraryVM: LibraryViewModel

    var body: some View {
        Picker(
            "Library",
            selection: Binding(
                get: { libraryVM.currentLibrary?.id },
                set: { id in
                    if let lib = libraryVM.libraries.first(where: { $0.id == id }) {
                        libraryVM.selectLibrary(lib)
                    }
                }
            )
        ) {
            if libraryVM.currentLibrary == nil {
                Text("Select Library").tag(nil as UUID?)
            }
            ForEach(libraryVM.libraries) { library in
                Text(library.name).tag(library.id as UUID?)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .help("Recording library")
    }
}

struct OpenLibraryFolderButton: View {
    @ObservedObject var libraryVM: LibraryViewModel

    var body: some View {
        Button {
            openLibraryFolder()
        } label: {
            Image(systemName: "folder")
        }
        .help("Open Library Folder")
        .disabled(libraryVM.currentLibrary == nil)
    }

    private func openLibraryFolder() {
        guard let library = libraryVM.currentLibrary,
            let url = library.resolvedDirectoryURL()
        else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
    }
}

struct CreateLibraryButton: View {
    @ObservedObject var libraryVM: LibraryViewModel

    var body: some View {
        Button {
            libraryVM.createLibrary(name: "Library")
        } label: {
            Label("Create Library…", systemImage: "folder.badge.plus")
        }
    }
}
