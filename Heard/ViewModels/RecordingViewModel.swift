import SwiftUI
import SwiftData
import AppKit
import Combine

@MainActor
final class RecordingViewModel: ObservableObject {
    struct RecentRecording: Identifiable, Equatable {
        let id: UUID
        let persistentID: UUID?
        let title: String?
        let artist: String?
        let album: String?
        let fileName: String
        let startedAt: Date
    }

    @Published var recentRecordings: [RecentRecording] = []

    @Published var isRecording = false
    @Published var currentTitle: String?
    @Published var currentArtist: String?
    @Published var currentAlbum: String?
    @Published var currentFileName: String?
    @Published var elapsedTime: TimeInterval = 0
    @Published var errorMessage: String?
    @Published var showError = false
    @Published var outputDirectory: URL?
    @Published var isSetupComplete = false
    @Published var displayInfo: NowPlayingInfo?
    @Published var displayElapsed: TimeInterval = 0
    @Published var libraries: [MusicLibrary] = []
    @Published var currentLibrary: MusicLibrary?

    private var modelContext: ModelContext?
    private var displayElapsedTimer: Timer?

    private lazy var session: RecordingSession = {
        let s = RecordingSession { [weak self] info in
            self?.saveRecording(info)
        }
        return s
    }()

    private var timer: Timer?

    var hasOutputDirectory: Bool { outputDirectory != nil }
    var hasLibrary: Bool { currentLibrary != nil }

    func setup(with modelContext: ModelContext) {
        self.modelContext = modelContext

        if let savedDir = session.loadSavedOutputDirectory() {
            outputDirectory = savedDir
        }

        loadLibraries()

        if currentLibrary != nil, outputDirectory != nil {
            isSetupComplete = true
        }

        _ = NowPlayingMonitor.shared.addInfoObserver { [weak self] info in
            self?.displayInfo = info
        }
        NowPlayingMonitor.shared.start()
        startDisplayElapsedTimer()
    }

    private func startDisplayElapsedTimer() {
        displayElapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let info = self.displayInfo else { return }
                if info.isPlaying {
                    self.displayElapsed = info.estimatedElapsedTime() ?? 0
                } else {
                    self.displayElapsed = info.elapsedTime ?? 0
                }
            }
        }
    }

    func selectOutputDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Select Output Folder"
        panel.message = "Choose where to save your recordings"

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try session.setOutputDirectory(url)
                outputDirectory = url
                updateSetupComplete()
            } catch {
                showError(message: "Failed to access folder: \(error.localizedDescription)")
            }
        }
    }

    private func updateSetupComplete() {
        isSetupComplete = outputDirectory != nil && currentLibrary != nil
    }

    func selectLibrary(_ library: MusicLibrary) {
        currentLibrary = library
        session.setLibrary(folderName: library.folderName)
        updateSetupComplete()
    }

    func createLibrary(name: String) {
        guard let context = modelContext else { return }
        let library = MusicLibrary(name: name)
        context.insert(library)
        try? context.save()
        loadLibraries()
        if currentLibrary == nil {
            selectLibrary(library)
        }
    }

    func deleteLibrary(_ library: MusicLibrary) {
        guard let context = modelContext else { return }
        if currentLibrary?.id == library.id {
            currentLibrary = nil
            session.setLibrary(folderName: nil)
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

    func startRecording() {
        guard outputDirectory != nil, currentLibrary != nil else {
            showError(message: "Please select an output folder and a library first")
            return
        }

        Task {
            do {
                try await session.startRecording()
                isRecording = true
                subscribeToSession()
                startTimer()
            } catch {
                showError(message: "Failed to start recording: \(error.localizedDescription)")
            }
        }
    }

    func stopRecording() {
        Task {
            await session.stopRecording()
            isRecording = false
            stopTimer()
            resetDisplay()
        }
    }

    private func subscribeToSession() {
        currentFileName = session.currentFileName
        currentTitle = session.currentTrackTitle
        currentArtist = session.currentTrackArtist
        currentAlbum = session.currentTrackAlbum
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.tick()
            }
        }
    }

    private func tick() {
        self.currentFileName = session.currentFileName
        self.currentTitle = session.currentTrackTitle
        self.currentArtist = session.currentTrackArtist
        self.currentAlbum = session.currentTrackAlbum
        elapsedTime += 0.5
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func resetDisplay() {
        currentFileName = nil
        currentTitle = nil
        currentArtist = nil
        currentAlbum = nil
        elapsedTime = 0
    }

    private func saveRecording(_ info: RecordingSession.RecordingCompletedInfo) {
        // Persist if we have a model context, otherwise just keep recent entry in memory.
        if let context = modelContext {
            let recording = Recording(
                title: info.title,
                artist: info.artist,
                album: info.album,
                sourceAppName: info.sourceAppName,
                libraryFolder: info.libraryFolder,
                fileName: info.fileName,
                filePath: info.filePath,
                duration: info.duration,
                fileSize: info.fileSize,
                sampleRate: info.sampleRate,
                channels: info.channels,
                bitDepth: 16,
                startedAt: info.startedAt,
                isComplete: true
            )

            context.insert(recording)
            try? context.save()

            // Use persisted recording's id for the recent item
            let recent = RecentRecording(
                id: recording.id,
                persistentID: recording.id,
                title: info.title,
                artist: info.artist,
                album: info.album,
                fileName: info.fileName,
                startedAt: info.startedAt
            )

            recentRecordings.insert(recent, at: 0)
        } else {
            let recent = RecentRecording(
                id: UUID(),
                persistentID: nil,
                title: info.title,
                artist: info.artist,
                album: info.album,
                fileName: info.fileName,
                startedAt: info.startedAt
            )

            recentRecordings.insert(recent, at: 0)
        }

        if recentRecordings.count > 10 {
            recentRecordings.removeLast()
        }
    }

    func updateRecentRecording(id: UUID, title: String?, artist: String?, album: String?) {
        guard let index = recentRecordings.firstIndex(where: { $0.id == id }) else { return }

        let item = recentRecordings[index]
        let updated = RecentRecording(
            id: item.id,
            persistentID: item.persistentID,
            title: title,
            artist: artist,
            album: album,
            fileName: item.fileName,
            startedAt: item.startedAt
        )

        recentRecordings[index] = updated

        if let context = modelContext, let persistent = item.persistentID {
            let descriptor = FetchDescriptor<Recording>()
            if let rec = (try? context.fetch(descriptor))?.first(where: { $0.id == persistent }) {
                rec.title = title
                rec.artist = artist
                rec.album = album
                try? context.save()
            }
        }
    }

    private func showError(message: String) {
        errorMessage = message
        showError = true
    }
}
