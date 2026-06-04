import SwiftUI
import SwiftData
import Combine
import OSLog

@MainActor
final class LibraryViewModel: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.iHeard", category: "LibraryVM")

    @Published var libraries: [MusicLibrary] = []
    @Published var currentLibrary: MusicLibrary?
    @Published var isSetupComplete = false
    @Published var errorMessage: String?
    @Published var showError = false

    private var modelContext: ModelContext?
    private let pendingFolderWatcher = PendingFolderWatcher()
    private var watcherCancellable: AnyCancellable?

    var onFileStatesChanged: (([PendingFileState]) -> Void)?

    func setup(with modelContext: ModelContext) {
        self.modelContext = modelContext
        loadLibraries()

        if let library = currentLibrary, let dir = library.resolvedDirectoryURL() {
            pendingFolderWatcher.startWatching(libraryDirectory: dir)
        }

        if currentLibrary != nil {
            isSetupComplete = true
        }

        watcherCancellable = pendingFolderWatcher.$fileStates
            .receive(on: DispatchQueue.main)
            .sink { [weak self] fileStates in
                self?.onFileStatesChanged?(fileStates)
            }
    }

    func selectLibrary(_ library: MusicLibrary) {
        guard let directoryURL = library.resolvedDirectoryURL() else {
            showError(message: "Cannot access this library's directory. Please choose a new folder.")
            return
        }

        do {
            try setCurrentLibrary(library, directoryURL: directoryURL)
            currentLibrary = library
            updateSetupComplete()
        } catch {
            showError(message: "Failed to access library folder: \(error.localizedDescription)")
        }
    }

    func setCurrentLibrary(_ library: MusicLibrary, directoryURL: URL) throws {
        pendingFolderWatcher.stopWatching()
        pendingFolderWatcher.startWatching(libraryDirectory: directoryURL)
    }

    func createLibrary(name: String) {
        guard let context = modelContext else { return }
        guard let directoryURL = chooseLibraryDirectory(defaultName: name) else { return }

        do {
            let library = try MusicLibrary(name: name, directoryURL: directoryURL)
            context.insert(library)
            try? context.save()
            loadLibraries()
            selectLibrary(library)
        } catch {
            showError(message: "Failed to create library: \(error.localizedDescription)")
        }
    }

    func changeLibraryDirectory(_ library: MusicLibrary) {
        guard let context = modelContext else { return }
        guard let directoryURL = chooseLibraryDirectory(defaultName: library.name) else { return }

        do {
            try library.setDirectory(directoryURL)
            try context.save()

            if currentLibrary?.id == library.id {
                selectLibrary(library)
            } else {
                loadLibraries()
            }
        } catch {
            showError(message: "Failed to update library folder: \(error.localizedDescription)")
        }
    }

    func deleteLibrary(_ library: MusicLibrary) {
        guard let context = modelContext else { return }
        if currentLibrary?.id == library.id {
            currentLibrary = nil
            pendingFolderWatcher.stopWatching()
        }
        context.delete(library)
        try? context.save()
        loadLibraries()
        updateSetupComplete()
    }

    private func loadLibraries() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<MusicLibrary>(sortBy: [SortDescriptor(\.createdAt)])
        libraries = (try? context.fetch(descriptor)) ?? []

        if currentLibrary == nil, let first = libraries.first {
            selectLibrary(first)
        }
    }

    private func updateSetupComplete() {
        isSetupComplete = currentLibrary != nil
    }

    private func chooseLibraryDirectory(defaultName: String) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Folder"
        panel.message = "Choose a folder for the library \"\(defaultName)\""

        if panel.runModal() == .OK {
            return panel.url
        }

        return nil
    }

    private func showError(message: String) {
        errorMessage = message
        showError = true
    }
}
