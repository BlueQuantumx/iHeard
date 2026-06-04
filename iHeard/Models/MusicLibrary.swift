import Foundation
import SwiftData

@Model
final class MusicLibrary {
    var id: UUID
    var name: String
    var directoryPath: String
    var directoryBookmarkData: Data?
    var createdAt: Date

    init(name: String, directoryURL: URL) throws {
        self.id = UUID()
        self.name = name
        self.directoryPath = directoryURL.path
        self.directoryBookmarkData = try directoryURL.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        self.createdAt = Date()
    }

    func setDirectory(_ directoryURL: URL) throws {
        directoryPath = directoryURL.path
        directoryBookmarkData = try directoryURL.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    func resolvedDirectoryURL() -> URL? {
        guard !directoryPath.isEmpty else { return nil }

        if let directoryBookmarkData {
            var isStale = false
            if let url = try? URL(
                resolvingBookmarkData: directoryBookmarkData,
                options: .withSecurityScope,
                bookmarkDataIsStale: &isStale
            ) {
                if isStale {
                    try? setDirectory(url)
                }
                return url
            }
        }

        return URL(fileURLWithPath: directoryPath, isDirectory: true)
    }

    var displayPath: String {
        resolvedDirectoryURL()?.path ?? directoryPath
    }
}
