import Foundation

enum FileNameGenerator {
    static func generate(
        title: String?,
        artist: String?,
        album: String?,
        defaultPrefix: String = "Recording"
    ) -> String {
        let sanitizedTitle = sanitizePathComponent(title)
        let sanitizedArtist = sanitizePathComponent(artist)

        if let title = sanitizedTitle, !title.isEmpty {
            if let artist = sanitizedArtist, !artist.isEmpty {
                return "\(artist) - \(title).m4a"
            }
            return "\(title).m4a"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let timestamp = formatter.string(from: Date())
        return "\(defaultPrefix) \(timestamp).m4a"
    }

    static func sanitizePathComponent(_ string: String?) -> String? {
        guard let string else { return nil }
        let invalidChars = CharacterSet(charactersIn: "/\\?%*:|\"<>")
        let components = string.components(separatedBy: invalidChars)
        let cleaned = components.joined(separator: "_")
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func sanitizedFolderName(_ name: String?, fallback: String) -> String {
        if let sanitized = sanitizePathComponent(name) {
            return sanitized
        }
        return sanitizePathComponent(fallback) ?? fallback
    }
}
