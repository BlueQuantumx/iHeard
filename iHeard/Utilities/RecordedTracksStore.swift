import Foundation
import OSLog

struct RecordedTrack: Codable, Identifiable {
    let title: String
    let artist: String?
    let album: String?
    let identifier: String
    let recordedAt: Date

    var id: String { identifier }
}

final class RecordedTracksStore {
    private let logger = Logger(subsystem: "top.zeluyix.iHeard", category: "RecordedTracks")
    private let storeURL: URL
    private var tracks: [String: RecordedTrack] = [:]

    init(directoryURL: URL) {
        storeURL = directoryURL.appendingPathComponent(".heard_recorded.json")
        load()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: storeURL.path),
            let data = try? Data(contentsOf: storeURL),
            let decoded = try? JSONDecoder().decode([RecordedTrack].self, from: data)
        else { return }

        for track in decoded {
            tracks[track.identifier] = track
        }
        logger.info("Loaded \(self.tracks.count) recorded tracks")
    }

    private func save() {
        let list = Array(tracks.values).sorted { $0.recordedAt > $1.recordedAt }
        do {
            let data = try JSONEncoder().encode(list)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            logger.error("Failed to save recorded tracks: \(error.localizedDescription)")
        }
    }

    func isRecorded(identifier: String?, title: String?, artist: String?) -> Bool {
        if let id = identifier, !id.isEmpty, tracks[id] != nil {
            return true
        }

        guard let title else { return false }

        let lookupKey = [title, artist].compactMap { $0 }.joined(separator: "||").lowercased()
        return tracks.values.contains { track in
            let existingKey = [track.title, track.artist].compactMap { $0 }.joined(separator: "||")
                .lowercased()
            return existingKey == lookupKey
        }
    }

    func markRecorded(identifier: String?, title: String?, artist: String?, album: String?) {
        var dedupKey = identifier ?? ""
        if dedupKey.isEmpty {
            dedupKey = [title, artist].compactMap { $0 }.joined(separator: "||")
        }
        guard !dedupKey.isEmpty else { return }

        let track = RecordedTrack(
            title: title ?? "Unknown",
            artist: artist,
            album: album,
            identifier: dedupKey,
            recordedAt: Date()
        )
        tracks[dedupKey] = track
        save()
        logger.info("Marked as recorded: \(track.title)")
    }
}
