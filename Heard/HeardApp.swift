import SwiftUI
import SwiftData

@main
struct HeardApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([Recording.self, MusicLibrary.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 720, minHeight: 500)
        }
        .modelContainer(sharedModelContainer)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
    }
}
