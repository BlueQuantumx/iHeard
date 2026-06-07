import AVFoundation
import Combine
import CoreMedia
import Foundation
import OSLog

enum TrackRetentionPolicy {
    static let freshTrackThreshold: TimeInterval = 1
    static let naturalEndTolerance: TimeInterval = 1
    static let minimumSavedDurationWithoutMetadata: TimeInterval = 30

    static func isFreshTrack(
        _ info: NowPlayingInfo,
        at referenceDate: Date = Date()
    ) -> Bool {
        guard let elapsed = info.estimatedElapsedTime(at: referenceDate) else {
            return false
        }
        return elapsed < freshTrackThreshold
    }

    static func isFullTrack(
        _ info: NowPlayingInfo,
        at referenceDate: Date = Date()
    ) -> Bool {
        guard let elapsed = info.estimatedElapsedTime(at: referenceDate),
            let duration = info.duration
        else {
            return false
        }
        return elapsed > duration - naturalEndTolerance
    }
}

struct ErrorInfo: Identifiable {
    let id = UUID()
    let message: String
}

@MainActor
final class MonitorSession: ObservableObject {
    enum TrackStates: CustomStringConvertible {
        var description: String {
            switch self {
                case .waiting:
                    "waiting"
                case .recording(_, _):
                    "recording"
            }
        }

        case waiting
        case recording(NowPlayingInfo, AudioEncoder?)
        //        case discarded(NowPlayingInfo)
    }

    func transform(_ state: TrackStates, _ info: NowPlayingInfo) -> TrackStates {
        logger.info("Transforming from \(state)")
        switch state {
            case .waiting:
                if TrackRetentionPolicy.isFreshTrack(info) {
                    if tryStartNewTrack(info) {
                        let encoder = AudioEncoder(useMemoryBuffer: true)
                        encoder.setMetadata(
                            makeMetadataItems(
                                title: info.title,
                                artist: info.artist,
                                album: info.album,
                                artworkData: info.artworkData,
                                artworkMimeType: info.artworkMimeType
                            )
                        )
                        do {
                            try encoder.open()
                            return .recording(info, encoder)
                        } catch {
                            logger.error(
                                "Failed to open encoder: \(error.localizedDescription)"
                            )
                            errorInfo = .init(message: "Failed to start recording")
                            return .waiting
                        }
                    } else {
                        return .waiting
                    }
                }
            case .recording(let recordingInfo, let encoder):
                if !info.isPlaying
                    || recordingInfo.trackIdentifier != info.trackIdentifier
                {
                    if TrackRetentionPolicy.isFullTrack(recordingInfo) {
                        logger.info("Finalizing last track")
                        Task {
                            guard let encoder else { return }
                            await finalizeCurrentTrack(encoder)
                        }
                    } else {
                        logger.info("Discarded last track")
                    }
                    return transform(.waiting, info)
                }
                // Same track still playing: update encoder metadata if artwork arrives
                if let encoder = encoder,
                    let artworkData = info.artworkData,
                    recordingInfo.artworkData == nil
                {
                    encoder.setMetadata(
                        makeMetadataItems(
                            title: info.title,
                            artist: info.artist,
                            album: info.album,
                            artworkData: artworkData,
                            artworkMimeType: info.artworkMimeType
                        )
                    )
                }
                return .recording(info, encoder)
        }
        return state
    }

    private let logger = Logger(
        subsystem: "top.zeluyix.iHeard",
        category: "Session"
    )

    @Published var isMonitoring = false
    @Published var isRecordingTrack = false
    @Published var currentTrackTitle: String?
    @Published var currentTrackArtist: String?
    @Published var currentTrackAlbum: String?
    @Published var currentFileName: String?
    @Published var currentLibraryIdentifier: String?
    @Published var errorInfo: ErrorInfo?

    let captureEngine = AudioCaptureEngine()

    private var infoObserverToken: NowPlayingMonitor.ObserverToken?
    private var currentLibraryURL: URL?
    private var currentLibraryAccessURL: URL?
    private var recordedStore: RecordedTracksStore?
    private var currentTrackInfo: NowPlayingInfo?
    private var previousTrackInfo: NowPlayingInfo?

    private var trackState: TrackStates = .waiting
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
        let folderName = FileNameGenerator.sanitizedFolderName(
            album,
            fallback: unknownAlbumFolderName
        )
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
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Cannot access the selected library folder"
                ]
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

    func confirmTrack(sourcePath: String, fileName: String, album: String?)
        -> String?
    {
        guard let pendingDir = pendingDirectory() else { return nil }
        guard let albumDir = albumDirectory(for: album) else { return nil }
        guard ensureDirectoryExists(albumDir, label: "album") else {
            return nil
        }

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
            logger.error(
                "Failed to move confirmed track: \(error.localizedDescription)"
            )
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
        trackState = .waiting

        if let token = infoObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
        }

        infoObserverToken = NowPlayingMonitor.shared.addInfoObserver {
            [unowned self] info in
            Task { @MainActor in
                self.trackState = self.transform(trackState, info)

                if case .recording = self.trackState {
                    self.isRecordingTrack = true
                } else {
                    self.isRecordingTrack = false
                }

                self.currentTrackInfo = info
                self.currentTrackTitle = info.title
                self.currentTrackArtist = info.artist
                self.currentTrackAlbum = info.album
            }
        }

        captureEngine.onSampleBuffer = { [weak self] sampleBuffer in
            self?.handleAudioSample(sampleBuffer)
        }

        captureEngine.onError = { [weak self] error in
            Task { @MainActor in
                self?.errorInfo = .init(message: error.localizedDescription)
                self?.logger.error(
                    "Capture error: \(error.localizedDescription)"
                )
            }
        }
    }

    func startMonitoring() async throws {
        guard libraryDirectory != nil else {
            throw NSError(
                domain: "RecordingSession",
                code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey: "No library directory set"
                ]
            )
        }

        ensureRecordedStore()

        setup()

        do {
            try await captureEngine.startCapture()
        } catch {
            if let token = infoObserverToken {
                NowPlayingMonitor.shared.removeObserver(token)
                infoObserverToken = nil
            }
            throw error
        }

        isMonitoring = true
        logger.info("Recording session started, waiting for fresh track")
    }

    func stopRecording() async {
        if let token = infoObserverToken {
            NowPlayingMonitor.shared.removeObserver(token)
            infoObserverToken = nil
        }

        await captureEngine.stopCapture()

        switch trackState {
            case .recording(_, let audioEncoder):
                try? await audioEncoder?.close()
            default:
                break
        }
        trackState = .waiting

        isMonitoring = false
        isRecordingTrack = false
        currentFileName = nil
        currentTrackTitle = nil
        currentTrackArtist = nil
        currentTrackAlbum = nil
        logger.info("Recording session stopped")
    }

    private func tryStartNewTrack(_ info: NowPlayingInfo) -> Bool {
        let startPlaybackPosition = info.estimatedElapsedTime()
        logger.info(
            "tryStartNewTrack: title=\(info.title ?? "nil") elapsedNow=\(startPlaybackPosition.map{String($0)} ?? "nil")"
        )

        if recordedStore?.isRecorded(
            identifier: info.contentItemIdentifier,
            title: info.title,
            artist: info.artist
        ) == true {
            currentFileName = nil
            logger.info("Skipping already-recorded track: \(info.title ?? "?")")
            return false
        }

        let fileName = FileNameGenerator.generate(
            title: info.title,
            artist: info.artist,
            album: info.album
        )

        currentFileName = fileName
        logger.info("Fresh track: \(fileName)")
        return true
    }

    private func checkCurrentTrackIntegrity() {

    }

    private func finalizeCurrentTrack(_ encoder: AudioEncoder) async {
        let fileName = currentFileName ?? "unknown.m4a"

        var filePath = ""
        var fileSize: Int64 = 0

        if let pendingDir = pendingDirectory() {
            try? await encoder.close()
            if ensureDirectoryExists(pendingDir, label: "pending") {
                let fileURL = pendingDir.appendingPathComponent(fileName)
                let finalURL = uniqueFileURL(for: fileURL)
                do {
                    try await encoder.writeToFile(url: finalURL)
                    filePath = finalURL.path
                    fileSize =
                        (try? FileManager.default.attributesOfItem(
                            atPath: filePath
                        )[.size] as? Int64) ?? -1
                    logger.info("write file size: \(fileSize)")
                } catch {
                    logger.error(
                        "Failed to write pending file: \(error.localizedDescription)"
                    )
                }
            }
        } else {
            try? await encoder.close()
        }
        previousTrackInfo = nil
    }

    private var sampleCount: Int64 = 0

    private func handleAudioSample(_ sampleBuffer: CMSampleBuffer) {
        self.sampleCount += 1
        if self.sampleCount == 1 || self.sampleCount % 500 == 0 {
            logger.info(
                "handleAudioSample: received \(self.sampleCount) samples"
            )
        }
        guard case .recording(_, let encoder) = trackState, let encoder else {
            return
        }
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

    private func ensureDirectoryExists(_ url: URL, label: String) -> Bool {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: url.path) {
            return true
        }
        do {
            try fileManager.createDirectory(
                at: url,
                withIntermediateDirectories: true
            )
            return true
        } catch {
            logger.error(
                "Failed to create \(label) directory: \(error.localizedDescription)"
            )
            errorInfo = .init(message: "Failed to create \(label) folder")
            return false
        }
    }

    private func makeMetadataItems(
        title: String?,
        artist: String?,
        album: String?,
        artworkData: Data? = nil,
        artworkMimeType: String? = nil
    ) -> [AVMetadataItem] {
        var items: [AVMetadataItem] = []

        func add(_ identifier: AVMetadataIdentifier, value: String?) {
            guard let value, !value.isEmpty else { return }
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            item.extendedLanguageTag = "und"
            items.append(item)
        }

        add(.commonIdentifierTitle, value: title)
        add(.commonIdentifierArtist, value: artist)
        add(.commonIdentifierAlbumName, value: album)

        if let artworkData, !artworkData.isEmpty {
            let item = AVMutableMetadataItem()
            item.identifier = .commonIdentifierArtwork
            item.value = artworkData as NSData
            item.extendedLanguageTag = "und"
            items.append(item)
        }

        return items
    }
}
