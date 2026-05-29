import Foundation
import SwiftData

@Model
final class Recording {
    var id: UUID
    var title: String?
    var artist: String?
    var album: String?
    var sourceAppName: String?
    var libraryIdentifier: String?
    var fileName: String
    var filePath: String
    var duration: TimeInterval
    var fileSize: Int64
    var sampleRate: Double
    var channels: Int
    var bitDepth: Int
    var startedAt: Date
    var completedAt: Date
    var isComplete: Bool
    var passedRetention: Bool

    init(
        title: String? = nil,
        artist: String? = nil,
        album: String? = nil,
        sourceAppName: String? = nil,
        libraryIdentifier: String? = nil,
        fileName: String,
        filePath: String,
        duration: TimeInterval = 0,
        fileSize: Int64 = 0,
        sampleRate: Double = 44100,
        channels: Int = 2,
        bitDepth: Int = 16,
        startedAt: Date = Date(),
        isComplete: Bool = false,
        passedRetention: Bool = false
    ) {
        self.id = UUID()
        self.title = title
        self.artist = artist
        self.album = album
        self.sourceAppName = sourceAppName
        self.libraryIdentifier = libraryIdentifier
        self.fileName = fileName
        self.filePath = filePath
        self.duration = duration
        self.fileSize = fileSize
        self.sampleRate = sampleRate
        self.channels = channels
        self.bitDepth = bitDepth
        self.startedAt = startedAt
        self.completedAt = startedAt
        self.isComplete = isComplete
        self.passedRetention = passedRetention
    }
}
