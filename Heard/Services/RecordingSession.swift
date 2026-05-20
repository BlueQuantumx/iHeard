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

        if let expectedDuration, expectedDuration > 0 {
            let normalizedStart = min(max(startPlaybackPosition ?? 0, 0), expectedDuration)
            let expectedRemainingDuration = max(0, expectedDuration - normalizedStart)
            let recordedCoveredRemaining = recordedDuration >= max(0, expectedRemainingDuration - naturalEndTolerance)
            let finalPositionReachedEnd = (finalPlaybackPosition ?? 0) >= max(0, expectedDuration - naturalEndTolerance)
            endedNaturally = recordedCoveredRemaining || finalPositionReachedEnd
        } else {
            endedNaturally = recordedDuration >= minimumSavedDurationWithoutMetadata
        }

        return TrackRetentionDecision(
            shouldSave: !wasPaused && endedNaturally,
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
    @Published var currentLibraryFolder: String?
    @Published var errorMessage: String?

    let captureEngine = AudioCaptureEngine()

    private var infoObserverToken: NowPlayingMonitor.ObserverToken?
    private var trackChangeObserverToken: NowPlayingMonitor.ObserverToken?
    private var currentEncoder: AudioEncoder?
    private var outputDirectory: URL?
    private var outputBookmark: Data?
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
        let libraryFolder: String?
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

    private var libraryDirectory: URL? {
        guard let root = outputDirectory else { return nil }
        if let folder = currentLibraryFolder, !folder.isEmpty {
            return root.appendingPathComponent(folder, isDirectory: true)
        }
        return root
    }

    private func albumDirectory(for album: String?) -> URL? {
        guard let libraryDir = libraryDirectory else { return nil }
        let folderName = FileNameGenerator.sanitizedFolderName(album, fallback: unknownAlbumFolderName)
        return libraryDir.appendingPathComponent(folderName, isDirectory: true)
    }

    func setOutputDirectory(_ url: URL) throws {
        outputDirectory = url
        let bookmark = try url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        outputBookmark = bookmark
        UserDefaults.standard.set(bookmark, forKey: "OutputFolderBookmark")
        ensureRecordedStore()
    }

    func setLibrary(folderName: String?) {
        currentLibraryFolder = folderName
        ensureRecordedStore()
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
            ensureRecordedStore()
            return url
        }
        return nil
    }

    private func ensureRecordedStore() {
        guard let dir = libraryDirectory else { return }
        guard let root = outputDirectory, root.startAccessingSecurityScopedResource() else { return }
        defer { root.stopAccessingSecurityScopedResource() }

        guard ensureDirectoryExists(dir, label: "library") else { return }

        recordedStore = RecordedTracksStore(directoryURL: dir)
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
        guard libraryDirectory != nil, let rootDir = outputDirectory else {
            throw NSError(domain: "RecordingSession", code: -1,
                           userInfo: [NSLocalizedDescriptionKey: "No output directory set"])
        }

        guard rootDir.startAccessingSecurityScopedResource() else {
            throw NSError(domain: "RecordingSession", code: -2,
                           userInfo: [NSLocalizedDescriptionKey: "Cannot access output directory"])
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
            rootDir.stopAccessingSecurityScopedResource()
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
        guard let recDir = albumDirectory(for: info.album) else { return }
        guard ensureDirectoryExists(recDir, label: "album") else { return }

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

        let fileURL = recDir.appendingPathComponent(fileName)
        let finalURL = uniqueFileURL(for: fileURL)

        let encoder = AudioEncoder(fileURL: finalURL)
        encoder.setMetadata(makeMetadataItems(
            title: info.title,
            artist: info.artist,
            album: info.album
        ))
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

        encoder.setMetadata(makeMetadataItems(
            title: previousTrackInfo?.title ?? currentTrackInfo?.title,
            artist: previousTrackInfo?.artist ?? currentTrackInfo?.artist,
            album: previousTrackInfo?.album ?? currentTrackInfo?.album
        ))
        try? await encoder.close()

        let recordedDuration: TimeInterval
        if let start = trackStartTime {
            recordedDuration = Date().timeIntervalSince(start)
        } else {
            recordedDuration = 0
        }

        let finalTitle = previousTrackInfo?.title ?? currentTrackInfo?.title
        let finalArtist = previousTrackInfo?.artist ?? currentTrackInfo?.artist
        let finalAlbum = previousTrackInfo?.album ?? currentTrackInfo?.album
        let originalFileURL = encoder.fileURL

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
        var finalFileURL = originalFileURL

        if shouldSave, let albumDir = albumDirectory(for: finalAlbum), ensureDirectoryExists(albumDir, label: "album") {
            let desiredURL = albumDir.appendingPathComponent(originalFileURL.lastPathComponent)
            if desiredURL.path != originalFileURL.path {
                let uniqueURL = uniqueFileURL(for: desiredURL)
                do {
                    try FileManager.default.moveItem(at: originalFileURL, to: uniqueURL)
                    finalFileURL = uniqueURL
                } catch {
                    logger.error("Failed to move file to album folder: \(error.localizedDescription)")
                }
            }
        }

        let filePath = finalFileURL.path
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: filePath)[.size] as? Int64) ?? 0
        logger.info("finalize: file=\(finalFileURL.lastPathComponent) size=\(fileSize) recorded=\(String(format: "%.1f", recordedDuration))s start=\(startPlaybackLog)s final=\(finalPlaybackLog)s expected=\(expectedDurationLog)s shouldSave=\(shouldSave) paused=\(self.isTrackPaused) ended=\(endedNaturally)")

        if shouldSave {
            let info = RecordingCompletedInfo(
                title: finalTitle,
                artist: finalArtist,
                album: finalAlbum,
                sourceAppName: previousTrackInfo?.bundleIdentifier ?? currentTrackInfo?.bundleIdentifier,
                libraryFolder: currentLibraryFolder,
                fileName: finalFileURL.lastPathComponent,
                filePath: filePath,
                duration: recordedDuration,
                fileSize: fileSize,
                sampleRate: 44100,
                channels: 2,
                startedAt: trackStartTime ?? Date()
            )

            onRecordingComplete(info)
            recordedStore?.markRecorded(
                identifier: previousTrackInfo?.contentItemIdentifier ?? currentTrackInfo?.contentItemIdentifier,
                title: finalTitle,
                artist: finalArtist,
                album: finalAlbum
            )
            logger.info("Saved: \(finalFileURL.lastPathComponent) (\(String(format: "%.1f", recordedDuration))s)")
        } else {
            try? FileManager.default.removeItem(atPath: originalFileURL.path)

            var reasons: [String] = []
            if isTrackPaused { reasons.append("paused") }
            if !endedNaturally {
                reasons.append(
                    "not-ended(recorded=\(String(format: "%.1f", recordedDuration))s,start=\(startPlaybackLog)s,final=\(finalPlaybackLog)s,expected=\(expectedDurationLog)s)"
                )
            }
            logger.info("Discarded: \(originalFileURL.lastPathComponent) reasons: \(reasons.joined(separator: ", "))")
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
