import Combine
import OSLog
import SwiftUI

@MainActor
final class MonitoringViewModel: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.iHeard", category: "MonitoringVM")

    @Published var isMonitoring = false
    @Published var isRecordingTrack = false
    @Published var currentTitle: String?
    @Published var currentArtist: String?
    @Published var currentAlbum: String?
    @Published var currentFileName: String?
    @Published var elapsedTime: TimeInterval = 0
    @Published var displayInfo: NowPlayingInfo?
    @Published var displayElapsed: TimeInterval = 0
    @Published var errorMessage: String?
    @Published var showError = false

    private lazy var session: MonitorSession = {
        let s = MonitorSession { [weak self] info in
            self?.onRecordingComplete?(info)
        }
        return s
    }()

    private var timer: Timer?
    private var displayElapsedTimer: Timer?
    private var infoObserverToken: NowPlayingMonitor.ObserverToken?

    var hasLibraryDirectory: Bool { session.hasLibraryDirectory }
    var recordingSession: MonitorSession { session }

    var onRecordingComplete: ((MonitorSession.RecordingCompletedInfo) -> Void)?

    func setupNowPlayingObserver() {
        infoObserverToken = NowPlayingMonitor.shared.addInfoObserver { [weak self] info in
            self?.displayInfo = info
        }
        NowPlayingMonitor.shared.start()
        startDisplayElapsedTimer()
    }

    private func startDisplayElapsedTimer() {
        displayElapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) {
            [weak self] _ in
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

    func setLibrary(identifier: String, directoryURL: URL) throws {
        try session.setLibrary(identifier: identifier, directoryURL: directoryURL)
    }

    func clearLibrary() {
        session.clearLibrary()
    }

    func startMonitoring() {
        guard session.hasLibraryDirectory else {
            showError(message: "Please select a library first")
            return
        }

        Task {
            do {
                try await session.startMonitoring()
                isMonitoring = true
                subscribeToSession()
                startTimer()
            } catch {
                showError(message: "Failed to start monitoring: \(error.localizedDescription)")
            }
        }
    }

    func stopRecording() {
        Task {
            await session.stopRecording()
            isMonitoring = false
            isRecordingTrack = false
            stopTimer()
            resetDisplay()
        }
    }

    private func subscribeToSession() {
        currentFileName = session.currentFileName
        currentTitle = session.currentTrackTitle
        currentArtist = session.currentTrackArtist
        currentAlbum = session.currentTrackAlbum
        isRecordingTrack = session.isRecordingTrack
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
        currentFileName = session.currentFileName
        currentTitle = session.currentTrackTitle
        currentArtist = session.currentTrackArtist
        currentAlbum = session.currentTrackAlbum
        isRecordingTrack = session.isRecordingTrack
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
        isRecordingTrack = false
        elapsedTime = 0
    }

    private func showError(message: String) {
        errorMessage = message
        showError = true
    }
}
