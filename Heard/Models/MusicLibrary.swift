import Foundation
import SwiftData

@Model
final class MusicLibrary {
    var id: UUID
    var name: String
    var folderName: String
    var createdAt: Date

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.folderName = MusicLibrary.sanitizeFolderName(name)
        self.createdAt = Date()
    }

    static func sanitizeFolderName(_ name: String) -> String {
        let invalidChars = CharacterSet(charactersIn: "/\\?%*:|\"<>")
        let components = name.components(separatedBy: invalidChars)
        let cleaned = components.joined(separator: "_")
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Library" : trimmed
    }
}
