import SwiftUI
import SwiftData
import Combine
import OSLog
import AVFoundation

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

    func reconcileRecordings(from fileStates: [PendingFileState], currentLibraryID: String?) {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<Recording>(
            predicate: #Predicate { !$0.isComplete },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let currentPending = (try? context.fetch(descriptor)) ?? []

        var validPaths = Set<String>()

        for fileState in fileStates {
            validPaths.insert(fileState.filePath)
            let title = URL(fileURLWithPath: fileState.filePath).deletingPathExtension().lastPathComponent
            let existing = currentPending.first { $0.filePath == fileState.filePath }
            if let recording = existing {
                recording.title = title
                recording.fileSize = fileState.fileSize
            } else {
                let recording = Recording(
                    title: title,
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

        for record in currentPending where !validPaths.contains(record.filePath) && !record.filePath.isEmpty {
            context.delete(record)
            logger.info("reconcile: removed stale record for \(record.fileName)")
        }

        try? context.save()

        recentRecordings = fileStates.compactMap { fileState -> RecentRecording? in
            let fetchDescriptor = FetchDescriptor<Recording>()
            guard let recording = (try? context.fetch(fetchDescriptor))?.first(where: { $0.filePath == fileState.filePath }) else {
                let title = URL(fileURLWithPath: fileState.filePath).deletingPathExtension().lastPathComponent
                return RecentRecording(
                    id: UUID(),
                    persistentID: nil,
                    title: title,
                    artist: nil,
                    album: nil,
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
        if let existing = (try? context.fetch(descriptor))?.first(where: { $0.filePath == info.filePath }) {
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
        guard let recording = (try? context.fetch(descriptor))?.first(where: { $0.id == persistentID }) else { return }

        guard let newPath = session.confirmTrack(
            sourcePath: recording.filePath,
            fileName: recording.fileName,
            album: recording.album
        ) else {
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

    func saveMetadataWithReembedding(id: UUID, title: String?, artist: String?, album: String?) async throws {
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

    private func makeMetadataItems(title: String?, artist: String?, album: String?) -> [AVMutableMetadataItem] {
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

    private func reembedMetadata(in fileURL: URL, title: String?, artist: String?, album: String?) async throws {
        let asset = AVAsset(url: fileURL)
        guard asset.isReadable else {
            logger.error("Cannot read file for metadata re-embedding: \(fileURL.path)")
            return
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            logger.error("Failed to create export session for metadata re-embedding")
            return
        }

        exportSession.outputURL = tempURL
        exportSession.outputFileType = .m4a
        exportSession.metadata = makeMetadataItems(title: title, artist: artist, album: album)
        exportSession.shouldOptimizeForNetworkUse = false

        await exportSession.export()

        guard exportSession.status == .completed else {
            if let error = exportSession.error {
                logger.error("Metadata re-embedding failed: \(error.localizedDescription)")
            }
            try? FileManager.default.removeItem(at: tempURL)
            return
        }

        try FileManager.default.removeItem(at: fileURL)
        try FileManager.default.moveItem(at: tempURL, to: fileURL)
        logger.info("Metadata re-embedded successfully for \(fileURL.lastPathComponent)")
    }
}
