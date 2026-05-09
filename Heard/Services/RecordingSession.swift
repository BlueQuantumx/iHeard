import Foundation
import OSLog
import Combine
import CoreMedia

@MainActor
final class RecordingSession: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "Session")

    @Published var isRecording = false
    @Published var currentTrackTitle: String?
    @Published var currentTrackArtist: String?
    @Published var currentTrackAlbum: String?
    @Published var currentFileName: String?
    @Published var errorMessage: String?

    let captureEngine = AudioCaptureEngine()

    private var infoObserverToken: NowPlayingMonitor.ObserverToken?
    private var trackChangeObserverToken: NowPlayingMonitor.ObserverToken?
    private var currentEncoder: AudioEncoder?
    private var outputDirectory: URL?
    private var outputBookmark: Data?
    private var recordedStore: RecordedTracksStore?
    private var trackStartTime: Date?
    private var currentTrackInfo: NowPlayingInfo?
    private var expectedTrackDuration: TimeInterval?
    private var isWaitingForFreshTrack = true

    private let onRecordingComplete: (RecordingCompletedInfo) -> Void

    struct RecordingCompletedInfo {
        let title: String?
        let artist: String?
        let album: String?
        let sourceAppName: String?
        let fileName: String
        let filePath: String
        let duration: TimeInterval
        let fileSize: Int64
        let sampleRate: Double
        let channels: Int
        let startedAt: Date
    }

    init(onRecordingComplete: @escaping (RecordingCompletedInfo) -> Void) {
        self.onRecordingComplete = onRecordingComplete
    }

    var hasOutputDirectory: Bool { outputDirectory != nil }

    func setOutputDirectory(_ url: URL) throws {
        outputDirectory = url
        recordedStore = RecordedTracksStore(directoryURL: url)
        let bookmark = try url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        outputBookmark = bookmark
        UserDefaults.standard.set(bookmark, forKey: "OutputFolderBookmark")
    }

    func loadSavedOutputDirectory() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: "OutputFolderBookmark") else {
            return nil
        }
        var isStale = false
        if let url = try? URL(
            resolvingBookmarkData: data,
            options: .withSecurityScope,
            bookmarkDataIsStale: &isStale
        ) {
            outputBookmark = data
            outputDirectory = url
            return url
        }
        return nil
    }

    func setup() {
        if let token = infoObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
        }
        if let token = trackChangeObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
        }

        infoObserverToken = NowPlayingMonitor.shared.addInfoObserver { [weak self] info in
            Task { @MainActor in
                self?.currentTrackInfo = info
                self?.currentTrackTitle = info.title
                self?.currentTrackArtist = info.artist
                self?.currentTrackAlbum = info.album

                if self?.isWaitingForFreshTrack == true, info.elapsedTime ?? 99 < 3 {
                    self?.tryStartNewTrack(info)
                }
            }
        }

        trackChangeObserverToken = NowPlayingMonitor.shared.addTrackChangeObserver { [weak self] info in
            Task { @MainActor in
                self?.handleTrackChange(info)
            }
        }

        captureEngine.onSampleBuffer = { [weak self] sampleBuffer in
            self?.handleAudioSample(sampleBuffer)
        }

        captureEngine.onError = { [weak self] error in
            Task { @MainActor in
                self?.errorMessage = error.localizedDescription
                self?.logger.error("Capture error: \(error.localizedDescription)")
            }
        }
    }

    func startRecording() async throws {
        guard let outputDir = outputDirectory else {
            throw NSError(domain: "RecordingSession", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "No output directory set"])
        }

        guard outputDir.startAccessingSecurityScopedResource() else {
            throw NSError(domain: "RecordingSession", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "Cannot access output directory"])
        }

        isWaitingForFreshTrack = true

        setup()

        do {
            try await captureEngine.startCapture()
        } catch {
            if let token = infoObserverToken {
                NowPlayingMonitor.shared.removeObserver(token)
                infoObserverToken = nil
            }
            if let token = trackChangeObserverToken {
                NowPlayingMonitor.shared.removeObserver(token)
                trackChangeObserverToken = nil
            }
            outputDir.stopAccessingSecurityScopedResource()
            throw error
        }

        isRecording = true
        logger.info("Recording session started, waiting for fresh track")
    }

    func stopRecording() async {
        if let token = infoObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
            infoObserverToken = nil
        }
        if let token = trackChangeObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
            trackChangeObserverToken = nil
        }

        await captureEngine.stopCapture()

        await finalizeCurrentTrack()

        if let dir = outputDirectory {
            dir.stopAccessingSecurityScopedResource()
        }

        isRecording = false
        isWaitingForFreshTrack = true
        currentFileName = nil
        currentTrackTitle = nil
        currentTrackArtist = nil
        currentTrackAlbum = nil
        logger.info("Recording session stopped")
    }

    private func handleTrackChange(_ info: NowPlayingInfo) {
        guard isRecording else { return }
        Task {
            await finalizeCurrentTrack()

            if info.elapsedTime ?? 99 < 3 {
                tryStartNewTrack(info)
            } else {
                isWaitingForFreshTrack = true
                currentFileName = nil
                logger.info("Skipping non-fresh track (\(info.elapsedTime ?? 0)s elapsed)")
            }
        }
    }

    private func tryStartNewTrack(_ info: NowPlayingInfo) {
        guard let outputDir = outputDirectory else { return }

        if recordedStore?.isRecorded(
            identifier: info.contentItemIdentifier,
            title: info.title,
            artist: info.artist
        ) == true {
            isWaitingForFreshTrack = true
            currentFileName = nil
            logger.info("Skipping already-recorded track: \(info.title ?? "?")")
            return
        }

        isWaitingForFreshTrack = false
        expectedTrackDuration = info.duration

        let fileName = FileNameGenerator.generate(
            title: info.title,
            artist: info.artist,
            album: info.album
        )

        let fileURL = outputDir.appendingPathComponent(fileName)
        let finalURL = uniqueFileURL(for: fileURL)

        let encoder = AudioEncoder(fileURL: finalURL)
        do {
            try encoder.open(sampleRate: 44100, channels: 2)
            currentEncoder = encoder
            currentFileName = finalURL.lastPathComponent
            trackStartTime = Date()
            logger.info("Fresh track: \(finalURL.lastPathComponent)")
        } catch {
            logger.error("Failed to open encoder: \(error.localizedDescription)")
            errorMessage = "Failed to create recording file"
        }
    }

    private func finalizeCurrentTrack() async {
        guard let encoder = currentEncoder else { return }

        try? await encoder.close()

        let recordedDuration: TimeInterval
        if let start = trackStartTime {
            recordedDuration = Date().timeIntervalSince(start)
        } else {
            recordedDuration = 0
        }

        let filePath = encoder.fileURL.path
        let fileURL = encoder.fileURL

        let isComplete: Bool
        if let expected = expectedTrackDuration, expected > 0 {
            isComplete = recordedDuration >= expected * 0.85
        } else {
            isComplete = recordedDuration >= 30
        }

        if isComplete {
            let fileSize = (try? FileManager.default.attributesOfItem(atPath: filePath)[.size] as? Int64) ?? 0

            let info = RecordingCompletedInfo(
                title: currentTrackInfo?.title,
                artist: currentTrackInfo?.artist,
                album: currentTrackInfo?.album,
                sourceAppName: currentTrackInfo?.bundleIdentifier,
                fileName: fileURL.lastPathComponent,
                filePath: filePath,
                duration: recordedDuration,
                fileSize: fileSize,
                sampleRate: 44100,
                channels: 2,
                startedAt: trackStartTime ?? Date()
            )

            onRecordingComplete(info)
            recordedStore?.markRecorded(
                identifier: currentTrackInfo?.contentItemIdentifier,
                title: currentTrackInfo?.title,
                artist: currentTrackInfo?.artist,
                album: currentTrackInfo?.album
            )
            logger.info("Saved complete: \(fileURL.lastPathComponent) (\(recordedDuration)s)")
        } else {
            try? FileManager.default.removeItem(atPath: filePath)
            logger.info("Discarded partial: \(fileURL.lastPathComponent) (\(recordedDuration)s / expected \(self.expectedTrackDuration ?? 0)s)")
        }

        currentEncoder = nil
        trackStartTime = nil
        expectedTrackDuration = nil
    }

    private func handleAudioSample(_ sampleBuffer: CMSampleBuffer) {
        guard let encoder = currentEncoder else { return }
        do {
            try encoder.write(sampleBuffer)
        } catch {
            logger.error("Write error: \(error.localizedDescription)")
        }
    }

    private func uniqueFileURL(for url: URL) -> URL {
        let base = url.deletingPathExtension()
        let ext = url.pathExtension
        var counter = 1
        var result = url

        while FileManager.default.fileExists(atPath: result.path) {
            result = URL(fileURLWithPath: "\(base.path) \(counter).\(ext)")
            counter += 1
        }

        return result
    }
}
