import SwiftUI
import SwiftData
import AppKit
import Combine

@MainActor
final class RecordingViewModel: ObservableObject {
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

    private var modelContext: ModelContext?
    private var displayMonitor: NowPlayingMonitor?

    private lazy var session: RecordingSession = {
        let s = RecordingSession { [weak self] info in
            self?.saveRecording(info)
        }
        return s
    }()

    private var timer: Timer?

    var hasOutputDirectory: Bool { outputDirectory != nil }

    func setup(with modelContext: ModelContext) {
        self.modelContext = modelContext

        if let savedDir = session.loadSavedOutputDirectory() {
            outputDirectory = savedDir
            isSetupComplete = true
        }

        startDisplayMonitor()
    }

    private func startDisplayMonitor() {
        let monitor = NowPlayingMonitor()
        monitor.onInfoUpdated = { [weak self] info in
            Task { @MainActor [weak self] in
                self?.displayInfo = info
            }
        }
        monitor.start()
        displayMonitor = monitor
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
                isSetupComplete = true
            } catch {
                showError(message: "Failed to access folder: \(error.localizedDescription)")
            }
        }
    }

    func startRecording() {
        guard outputDirectory != nil else {
            showError(message: "Please select an output folder first")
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
            Task { @MainActor in
                self?.tick()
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
        guard let context = modelContext else { return }

        let recording = Recording(
            title: info.title,
            artist: info.artist,
            album: info.album,
            sourceAppName: info.sourceAppName,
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
    }

    private func showError(message: String) {
        errorMessage = message
        showError = true
    }
}
