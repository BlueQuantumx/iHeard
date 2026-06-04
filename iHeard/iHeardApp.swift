import OSLog
import SwiftData
import SwiftUI

@main
struct iHeardApp: App {
    private static let logger = Logger(
        subsystem: "top.zeluyix.iHeard",
        category: "App"
    )

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([Recording.self, MusicLibrary.self])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )

        do {
            return try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
        } catch {
            Self.logger.warning(
                "ModelContainer creation failed, removing store: \(error.localizedDescription)"
            )
            let storeURL = modelConfiguration.url
            let fileManager = FileManager.default
            let parentDir = storeURL.deletingLastPathComponent()
            let baseName = storeURL.deletingPathExtension().lastPathComponent
            if let contents = try? fileManager.contentsOfDirectory(
                at: parentDir,
                includingPropertiesForKeys: nil
            ) {
                for file in contents
                where file.lastPathComponent.hasPrefix(baseName) {
                    try? fileManager.removeItem(at: file)
                }
            }
            try? fileManager.removeItem(at: storeURL)
            do {
                return try ModelContainer(
                    for: schema,
                    configurations: [modelConfiguration]
                )
            } catch {
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 900, minHeight: 560)
        }
        .modelContainer(sharedModelContainer)
        .windowResizability(.contentMinSize)

        Settings {
            SettingsView()
                .modelContainer(sharedModelContainer)
        }
    }
}
