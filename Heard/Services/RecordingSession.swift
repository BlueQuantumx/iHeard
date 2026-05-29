import Foundation
import OSLog
import Combine
import CoreMedia
import AVFoundation

enum TrackRetentionPolicy {
    static let freshTrackThreshold: TimeInterval = 3
    static let naturalEndTolerance: TimeInterval = 2
    static let minimumSavedDurationWithoutMetadata: TimeInterval = 30

    static func isFreshTrack(_ info: NowPlayingInfo, at referenceDate: Date = Date()) -> Bool {
        guard let elapsed = info.estimatedElapsedTime(at: referenceDate) else { return false }
        return elapsed < freshTrackThreshold
    }

    static func evaluate(
        expectedDuration: TimeInterval?,
        recordedDuration: TimeInterval,
        startPlaybackPosition: TimeInterval?,
        finalPlaybackPosition: TimeInterval?,
        wasPaused: Bool
    ) -> TrackRetentionDecision {
        let endedNaturally: Bool
        let nearExpectedEnd: Bool

        if let expectedDuration, expectedDuration > 0 {
            let normalizedStart = min(max(startPlaybackPosition ?? 0, 0), expectedDuration)
            let expectedRemainingDuration = max(0, expectedDuration - normalizedStart)
            let recordedCoveredRemaining = recordedDuration >= max(0, expectedRemainingDuration - naturalEndTolerance)
            nearExpectedEnd = (finalPlaybackPosition ?? 0) >= max(0, expectedDuration - naturalEndTolerance)
            endedNaturally = recordedCoveredRemaining || nearExpectedEnd
        } else {
            nearExpectedEnd = false
            endedNaturally = recordedDuration >= minimumSavedDurationWithoutMetadata
        }

        return TrackRetentionDecision(
            shouldSave: (!wasPaused || nearExpectedEnd) && endedNaturally,
            endedNaturally: endedNaturally
        )
    }
}

struct TrackRetentionDecision {
    let shouldSave: Bool
    let endedNaturally: Bool
}

@MainActor
final class RecordingSession: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "Session")

    @Published var isRecording = false
    @Published var currentTrackTitle: String?
    @Published var currentTrackArtist: String?
    @Published var currentTrackAlbum: String?
    @Published var currentFileName: String?
    @Published var currentLibraryIdentifier: String?
    @Published var errorMessage: String?

    let captureEngine = AudioCaptureEngine()

    private var infoObserverToken: NowPlayingMonitor.ObserverToken?
    private var trackChangeObserverToken: NowPlayingMonitor.ObserverToken?
    private var currentEncoder: AudioEncoder?
    private var currentLibraryURL: URL?
    private var currentLibraryAccessURL: URL?
    private var recordedStore: RecordedTracksStore?
    private var trackStartTime: Date?
    private var trackStartPlaybackPosition: TimeInterval?
    private var currentTrackInfo: NowPlayingInfo?
    private var previousTrackInfo: NowPlayingInfo?
    private var expectedTrackDuration: TimeInterval?
    private var isWaitingForFreshTrack = true
    private var isTrackPaused = false
    private let unknownAlbumFolderName = "Unknown Album"

    private let onRecordingComplete: (RecordingCompletedInfo) -> Void

    struct RecordingCompletedInfo {
        let title: String?
        let artist: String?
        let album: String?
        let sourceAppName: String?
        let libraryIdentifier: String?
        let fileName: String
        let filePath: String
        let duration: TimeInterval
        let fileSize: Int64
        let sampleRate: Double
        let channels: Int
        let startedAt: Date
        let passedRetention: Bool
    }

    init(onRecordingComplete: @escaping (RecordingCompletedInfo) -> Void) {
        self.onRecordingComplete = onRecordingComplete
    }

    var hasLibraryDirectory: Bool { currentLibraryURL != nil }

    private var libraryDirectory: URL? {
        currentLibraryURL
    }

    private func albumDirectory(for album: String?) -> URL? {
        guard let libraryDir = libraryDirectory else { return nil }
        let folderName = FileNameGenerator.sanitizedFolderName(album, fallback: unknownAlbumFolderName)
        return libraryDir.appendingPathComponent(folderName, isDirectory: true)
    }

    func setLibrary(identifier: String?, directoryURL: URL?) throws {
        guard let directoryURL else {
            stopAccessingCurrentLibraryURL()
            currentLibraryIdentifier = nil
            currentLibraryURL = nil
            recordedStore = nil
            return
        }

        guard directoryURL.startAccessingSecurityScopedResource() else {
            throw NSError(
                domain: "RecordingSession",
                code: -3,
                userInfo: [NSLocalizedDescriptionKey: "Cannot access the selected library folder"]
            )
        }

        stopAccessingCurrentLibraryURL()
        currentLibraryIdentifier = identifier
        currentLibraryURL = directoryURL
        currentLibraryAccessURL = directoryURL
        ensureRecordedStore()
    }

    private func pendingDirectory() -> URL? {
        guard let libraryDir = libraryDirectory else { return nil }
        return libraryDir.appendingPathComponent("Pending", isDirectory: true)
    }

    func confirmTrack(sourcePath: String, fileName: String, album: String?) -> String? {
        guard let pendingDir = pendingDirectory() else { return nil }
        guard let albumDir = albumDirectory(for: album) else { return nil }
        guard ensureDirectoryExists(albumDir, label: "album") else { return nil }

        let sourceURL = URL(fileURLWithPath: sourcePath)
        let desiredURL = albumDir.appendingPathComponent(fileName)

        guard sourceURL.path.hasPrefix(pendingDir.path) else {
            logger.warning("confirmTrack: source not in pending directory")
            return sourcePath
        }

        let uniqueURL = uniqueFileURL(for: desiredURL)
        do {
            try FileManager.default.moveItem(at: sourceURL, to: uniqueURL)
            logger.info("Confirmed: moved to \(uniqueURL.path)")
            return uniqueURL.path
        } catch {
            logger.error("Failed to move confirmed track: \(error.localizedDescription)")
            return nil
        }
    }

    func clearLibrary() {
        stopAccessingCurrentLibraryURL()
        currentLibraryIdentifier = nil
        currentLibraryURL = nil
        recordedStore = nil
    }

    private func ensureRecordedStore() {
        guard let dir = libraryDirectory else { return }

        guard ensureDirectoryExists(dir, label: "library") else { return }

        recordedStore = RecordedTracksStore(directoryURL: dir)
    }

    private func stopAccessingCurrentLibraryURL() {
        if let currentLibraryAccessURL {
            currentLibraryAccessURL.stopAccessingSecurityScopedResource()
            self.currentLibraryAccessURL = nil
        }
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
                guard let self else { return }

                let previousInfo = self.currentTrackInfo
                let isSameTrack = previousInfo?.trackIdentifier == info.trackIdentifier

                if !isSameTrack {
                    self.previousTrackInfo = previousInfo
                }

                self.currentTrackInfo = info
                self.currentTrackTitle = info.title
                self.currentTrackArtist = info.artist
                self.currentTrackAlbum = info.album

                if self.currentEncoder != nil {
                    if !info.isPlaying {
                        self.isTrackPaused = true
                    }
                }

                if self.isWaitingForFreshTrack == true, TrackRetentionPolicy.isFreshTrack(info) {
                    self.tryStartNewTrack(info)
                } else if self.isWaitingForFreshTrack && self.currentEncoder == nil {
                    let estimatedElapsed = info.estimatedElapsedTime().map { String(format: "%.2f", $0) } ?? "nil"
                    self.logger.info("waiting: elapsedNow=\(estimatedElapsed)")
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
        guard libraryDirectory != nil else {
            throw NSError(domain: "RecordingSession", code: -1,
                           userInfo: [NSLocalizedDescriptionKey: "No library directory set"])
        }

        ensureRecordedStore()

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

            if TrackRetentionPolicy.isFreshTrack(info) {
                tryStartNewTrack(info)
            } else {
                isWaitingForFreshTrack = true
                currentFileName = nil
                let estimatedElapsed = info.estimatedElapsedTime().map { String(format: "%.2f", $0) } ?? "nil"
                logger.info("Skipping non-fresh track (\(estimatedElapsed)s elapsed now)")
            }
        }
    }

    private func tryStartNewTrack(_ info: NowPlayingInfo) {
        let startPlaybackPosition = info.estimatedElapsedTime()
        logger.info("tryStartNewTrack: title=\(info.title ?? "nil") elapsedNow=\(startPlaybackPosition.map{String($0)} ?? "nil") waiting=\(self.isWaitingForFreshTrack)")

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
        trackStartPlaybackPosition = startPlaybackPosition
        isTrackPaused = false
        previousTrackInfo = nil

        let fileName = FileNameGenerator.generate(
            title: info.title,
            artist: info.artist,
            album: info.album
        )

        let encoder = AudioEncoder(useMemoryBuffer: true)
        encoder.setMetadata(makeMetadataItems(
            title: info.title,
            artist: info.artist,
            album: info.album
        ))
        do {
            try encoder.open()
            currentEncoder = encoder
            currentFileName = fileName
            trackStartTime = Date()
            logger.info("Fresh track (memory): \(fileName)")
        } catch {
            logger.error("Failed to open memory encoder: \(error.localizedDescription)")
            errorMessage = "Failed to start recording"
        }
    }

    private func finalizeCurrentTrack() async {
        guard let encoder = currentEncoder else { return }

        let recordedDuration: TimeInterval
        if let start = trackStartTime {
            recordedDuration = Date().timeIntervalSince(start)
        } else {
            recordedDuration = 0
        }

        let finalTitle = previousTrackInfo?.title ?? currentTrackInfo?.title
        let finalArtist = previousTrackInfo?.artist ?? currentTrackInfo?.artist
        let finalAlbum = previousTrackInfo?.album ?? currentTrackInfo?.album

        let endedNaturally: Bool
        let finalPlaybackPosition = playbackPositionAtFinalization()
        let decision = TrackRetentionPolicy.evaluate(
            expectedDuration: expectedTrackDuration,
            recordedDuration: recordedDuration,
            startPlaybackPosition: trackStartPlaybackPosition,
            finalPlaybackPosition: finalPlaybackPosition,
            wasPaused: isTrackPaused
        )
        endedNaturally = decision.endedNaturally
        let shouldSave = decision.shouldSave
        let finalPlaybackLog = finalPlaybackPosition.map { String(format: "%.1f", $0) } ?? "nil"
        let startPlaybackLog = trackStartPlaybackPosition.map { String(format: "%.1f", $0) } ?? "nil"
        let expectedDurationLog = expectedTrackDuration.map { String(format: "%.1f", $0) } ?? "nil"
        let totalFrames = encoder.totalFramesWritten

        let fileName = currentFileName ?? "unknown.m4a"

        var filePath = ""
        var fileSize: Int64 = 0
        let savedToDisk = recordedDuration >= 1.0

        if savedToDisk, let pendingDir = pendingDirectory() {
            try? await encoder.close()
            if ensureDirectoryExists(pendingDir, label: "pending") {
                let fileURL = pendingDir.appendingPathComponent(fileName)
                let finalURL = uniqueFileURL(for: fileURL)
                do {
                    try await encoder.writeToFile(url: finalURL)
                    filePath = finalURL.path
                    fileSize = (try? FileManager.default.attributesOfItem(atPath: filePath)[.size] as? Int64) ?? 0
                } catch {
                    logger.error("Failed to write pending file: \(error.localizedDescription)")
                }
            }
        } else {
            try? await encoder.close()
        }

        if savedToDisk {
            logger.info("finalize: file=\(fileName) size=\(fileSize) recorded=\(String(format: "%.1f", recordedDuration))s start=\(startPlaybackLog)s final=\(finalPlaybackLog)s expected=\(expectedDurationLog)s shouldSave=\(shouldSave) paused=\(self.isTrackPaused) ended=\(endedNaturally) frames=\(totalFrames)")

            let info = RecordingCompletedInfo(
                title: finalTitle,
                artist: finalArtist,
                album: finalAlbum,
                sourceAppName: previousTrackInfo?.bundleIdentifier ?? currentTrackInfo?.bundleIdentifier,
                libraryIdentifier: currentLibraryIdentifier,
                fileName: fileName,
                filePath: filePath,
                duration: recordedDuration,
                fileSize: fileSize,
                sampleRate: 44100,
                channels: 2,
                startedAt: trackStartTime ?? Date(),
                passedRetention: shouldSave
            )

            onRecordingComplete(info)

            if shouldSave {
                recordedStore?.markRecorded(
                    identifier: previousTrackInfo?.contentItemIdentifier ?? currentTrackInfo?.contentItemIdentifier,
                    title: finalTitle,
                    artist: finalArtist,
                    album: finalAlbum
                )
                logger.info("Pending: \(fileName) (\(String(format: "%.1f", recordedDuration))s)")
            } else {
                var reasons: [String] = []
                if isTrackPaused { reasons.append("paused") }
                if !endedNaturally {
                    reasons.append(
                        "not-ended(recorded=\(String(format: "%.1f", recordedDuration))s,start=\(startPlaybackLog)s,final=\(finalPlaybackLog)s,expected=\(expectedDurationLog)s)"
                    )
                }
                logger.info("Kept in pending: \(fileName) reasons: \(reasons.joined(separator: ", "))")
            }
        } else {
            logger.info("Discarded (too short): \(fileName) (\(String(format: "%.1f", recordedDuration))s)")
        }

        currentEncoder = nil
        previousTrackInfo = nil
        trackStartTime = nil
        trackStartPlaybackPosition = nil
        expectedTrackDuration = nil
        isTrackPaused = false
    }

    private var sampleCount: Int64 = 0

    private func handleAudioSample(_ sampleBuffer: CMSampleBuffer) {
        guard let encoder = currentEncoder else {
            self.sampleCount += 1
            if self.sampleCount == 1 || self.sampleCount % 100 == 0 {
                logger.warning("handleAudioSample: no encoder (dropped \(self.sampleCount) samples)")
            }
            return
        }
        self.sampleCount = 0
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

    private func playbackPositionAtFinalization() -> TimeInterval? {
        if let previousTrackInfo {
            let referenceDate = currentTrackInfo?.timestamp ?? Date()
            return previousTrackInfo.estimatedElapsedTime(at: referenceDate)
        }

        return currentTrackInfo?.estimatedElapsedTime()
    }

    private func ensureDirectoryExists(_ url: URL, label: String) -> Bool {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: url.path) {
            return true
        }
        do {
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            return true
        } catch {
            logger.error("Failed to create \(label) directory: \(error.localizedDescription)")
            errorMessage = "Failed to create \(label) folder"
            return false
        }
    }

    private func makeMetadataItems(title: String?, artist: String?, album: String?) -> [AVMetadataItem] {
        var items: [AVMetadataItem] = []

        func add(_ identifier: AVMetadataIdentifier, value: String?) {
            guard let value, !value.isEmpty else { return }
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            items.append(item)
        }

        add(.commonIdentifierTitle, value: title)
        add(.commonIdentifierArtist, value: artist)
        add(.commonIdentifierAlbumName, value: album)

        return items
    }
}
