import AVFoundation
import Combine
import OSLog
import SwiftData
import SwiftUI

@MainActor
final class RecordingStore: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.iHeard", category: "RecordingStore")
    private weak var modelContext: ModelContext?

    struct RecentRecording: Identifiable, Equatable {
        let id: UUID
        let persistentID: UUID?
        let title: String?
        let artist: String?
        let album: String?
        let fileName: String
        let startedAt: Date
        let isConfirmed: Bool
        let passedRetention: Bool
    }

    @Published var recentRecordings: [RecentRecording] = []

    init(modelContext: ModelContext?) {
        self.modelContext = modelContext
    }

    func updateContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func reconcileRecordings(from fileStates: [PendingFileState], currentLibraryID: String?) async {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<Recording>(
            predicate: #Predicate { !$0.isComplete },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let currentPending = (try? context.fetch(descriptor)) ?? []

        var validPaths = Set<String>()
        var fileMetadata: [String: (title: String?, artist: String?, album: String?)] = [:]
        for fileState in fileStates {
            let (title, artist, album) = await Self.readFileMetadata(
                from: URL(fileURLWithPath: fileState.filePath))
            fileMetadata[fileState.filePath] = (title, artist, album)
        }

        for fileState in fileStates {
            validPaths.insert(fileState.filePath)
            let fileURL = URL(fileURLWithPath: fileState.filePath)
            let meta = fileMetadata[fileState.filePath]
            let displayTitle = meta?.title ?? fileURL.deletingPathExtension().lastPathComponent
            let existing = currentPending.first { $0.filePath == fileState.filePath }
            if let recording = existing {
                recording.title = displayTitle
                recording.artist = meta?.artist
                recording.album = meta?.album
                recording.fileSize = fileState.fileSize
            } else {
                let recording = Recording(
                    title: displayTitle,
                    artist: meta?.artist,
                    album: meta?.album,
                    libraryIdentifier: currentLibraryID,
                    fileName: fileState.fileName,
                    filePath: fileState.filePath,
                    duration: 0,
                    fileSize: fileState.fileSize,
                    startedAt: fileState.creationDate,
                    isComplete: false,
                    passedRetention: false
                )
                context.insert(recording)
                logger.info("reconcile: created record for \(fileState.fileName)")
            }
        }

        for record in currentPending
        where !validPaths.contains(record.filePath) && !record.filePath.isEmpty {
            context.delete(record)
            logger.info("reconcile: removed stale record for \(record.fileName)")
        }

        try? context.save()

        recentRecordings = fileStates.compactMap { fileState -> RecentRecording? in
            let fetchDescriptor = FetchDescriptor<Recording>()
            guard
                let recording = (try? context.fetch(fetchDescriptor))?.first(where: {
                    $0.filePath == fileState.filePath
                })
            else {
                let fileURL = URL(fileURLWithPath: fileState.filePath)
                let meta = fileMetadata[fileState.filePath]
                return RecentRecording(
                    id: UUID(),
                    persistentID: nil,
                    title: meta?.title ?? fileURL.deletingPathExtension().lastPathComponent,
                    artist: meta?.artist,
                    album: meta?.album,
                    fileName: fileState.fileName,
                    startedAt: fileState.creationDate,
                    isConfirmed: false,
                    passedRetention: false
                )
            }
            return RecentRecording(
                id: recording.id,
                persistentID: recording.id,
                title: recording.title,
                artist: recording.artist,
                album: recording.album,
                fileName: recording.fileName,
                startedAt: recording.startedAt,
                isConfirmed: false,
                passedRetention: recording.passedRetention
            )
        }
    }

    func saveRecording(_ info: MonitorSession.RecordingCompletedInfo) {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<Recording>()
        if let existing = (try? context.fetch(descriptor))?.first(where: {
            $0.filePath == info.filePath
        }) {
            existing.title = info.title
            existing.artist = info.artist
            existing.album = info.album
            existing.sourceAppName = info.sourceAppName
            existing.libraryIdentifier = info.libraryIdentifier
            existing.duration = info.duration
            existing.fileSize = info.fileSize
            existing.sampleRate = info.sampleRate
            existing.channels = info.channels
            existing.startedAt = info.startedAt
            existing.passedRetention = info.passedRetention
            try? context.save()
        } else {
            let recording = Recording(
                title: info.title,
                artist: info.artist,
                album: info.album,
                sourceAppName: info.sourceAppName,
                libraryIdentifier: info.libraryIdentifier,
                fileName: info.fileName,
                filePath: info.filePath,
                duration: info.duration,
                fileSize: info.fileSize,
                sampleRate: info.sampleRate,
                channels: info.channels,
                bitDepth: 16,
                startedAt: info.startedAt,
                isComplete: false,
                passedRetention: info.passedRetention
            )
            context.insert(recording)
            try? context.save()
        }
    }

    func confirmRecording(id: UUID, session: MonitorSession) {
        guard let context = modelContext else { return }
        guard let index = recentRecordings.firstIndex(where: { $0.id == id }) else { return }
        let item = recentRecordings[index]
        guard !item.isConfirmed, let persistentID = item.persistentID else { return }

        let descriptor = FetchDescriptor<Recording>()
        guard let recording = (try? context.fetch(descriptor))?.first(where: { $0.id == persistentID })
        else { return }

        guard
            let newPath = session.confirmTrack(
                sourcePath: recording.filePath,
                fileName: recording.fileName,
                album: recording.album
            )
        else {
            logger.error("Failed to move recording to album directory")
            return
        }

        recording.filePath = newPath
        recording.isComplete = true
        try? context.save()
    }

    func discardRecording(id: UUID) {
        guard let context = modelContext else { return }
        guard let index = recentRecordings.firstIndex(where: { $0.id == id }) else { return }
        let item = recentRecordings[index]
        guard !item.isConfirmed, let persistentID = item.persistentID else {
            recentRecordings.remove(at: index)
            return
        }

        let descriptor = FetchDescriptor<Recording>()
        if let recording = (try? context.fetch(descriptor))?.first(where: { $0.id == persistentID }) {
            let fileURL = URL(fileURLWithPath: recording.filePath)
            try? FileManager.default.removeItem(at: fileURL)
            context.delete(recording)
            try? context.save()
        }
    }

    func clearAllRecentRecordings() {
        let ids = recentRecordings.map { $0.id }
        logger.info("clearAllRecentRecordings: discarding \(ids.count) items")
        for id in ids {
            discardRecording(id: id)
        }
    }

    func saveMetadataWithReembedding(id: UUID, title: String?, artist: String?, album: String?)
        async throws
    {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<Recording>()
        guard let rec = (try? context.fetch(descriptor))?.first(where: { $0.id == id }) else { return }

        rec.title = title
        rec.artist = artist
        rec.album = album
        try? context.save()

        let fileURL = URL(fileURLWithPath: rec.filePath)
        guard FileManager.default.fileExists(atPath: rec.filePath) else { return }

        try await reembedMetadata(in: fileURL, title: title, artist: artist, album: album)
    }

    func updateMetadata(id: UUID, title: String?, artist: String?, album: String?) {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<Recording>()
        if let rec = (try? context.fetch(descriptor))?.first(where: { $0.id == id }) {
            rec.title = title
            rec.artist = artist
            rec.album = album
            try? context.save()
        }
    }

    func fetchRecording(id: UUID) -> Recording? {
        guard let context = modelContext else { return nil }
        let descriptor = FetchDescriptor<Recording>()
        return (try? context.fetch(descriptor))?.first(where: { $0.id == id })
    }

    private func makeMetadataItems(title: String?, artist: String?, album: String?)
        -> [AVMutableMetadataItem]
    {
        var items: [AVMutableMetadataItem] = []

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

        return items
    }

    private func reembedMetadata(in fileURL: URL, title: String?, artist: String?, album: String?)
        async throws
    {
        let asset = AVURLAsset(url: fileURL)
        guard (try? await asset.load(.isReadable)) == true else {
            logger.error("Cannot read file for metadata re-embedding: \(fileURL.path)")
            return
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")

        guard
            let exportSession = AVAssetExportSession(
                asset: asset, presetName: AVAssetExportPresetAppleM4A)
        else {
            logger.error("Failed to create export session for metadata re-embedding")
            return
        }

        let existingMetadata = (try? await asset.load(.commonMetadata)) ?? []
        let newItems = makeMetadataItems(title: title, artist: artist, album: album)

        let overrideKeys: Set<AVMetadataKey> = [.commonKeyTitle, .commonKeyArtist, .commonKeyAlbumName]
        var mergedItems: [AVMetadataItem] = []
        for item in existingMetadata {
            if let key = item.commonKey, overrideKeys.contains(key) {
                continue
            }
            mergedItems.append(item)
        }
        mergedItems.append(contentsOf: newItems)

        exportSession.metadata = mergedItems

        do {
            try await exportSession.export(to: tempURL, as: .m4a)
        } catch {
            logger.error("Metadata re-embedding failed: \(error.localizedDescription)")
            try? FileManager.default.removeItem(at: tempURL)
            return
        }

        try FileManager.default.removeItem(at: fileURL)
        try FileManager.default.moveItem(at: tempURL, to: fileURL)
        logger.info("Metadata re-embedded successfully for \(fileURL.lastPathComponent)")
    }

    static func readFileMetadata(from fileURL: URL) async -> (
        title: String?, artist: String?, album: String?
    ) {
        let asset = AVURLAsset(url: fileURL)
        let metadata = (try? await asset.load(.commonMetadata)) ?? []
        var title: String?
        var artist: String?
        var album: String?
        for item in metadata {
            let value = try? await item.load(.stringValue)
            switch item.commonKey {
                case .commonKeyTitle: title = value
                case .commonKeyArtist: artist = value
                case .commonKeyAlbumName: album = value
                default: break
            }
        }
        return (title, artist, album)
    }
}
