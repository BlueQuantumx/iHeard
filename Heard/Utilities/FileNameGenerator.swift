import Foundation

enum FileNameGenerator {
    static func generate(
        title: String?,
        artist: String?,
        album: String?,
        defaultPrefix: String = "Recording"
    ) -> String {
        let sanitizedTitle = sanitize(title)
        let sanitizedArtist = sanitize(artist)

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

    private static func sanitize(_ string: String?) -> String? {
        guard let string else { return nil }
        let invalidChars = CharacterSet(charactersIn: "/\\?%*:|\"<>")
        let components = string.components(separatedBy: invalidChars)
        let cleaned = components.joined(separator: "_")
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
