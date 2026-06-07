import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var monitoringVM = MonitoringViewModel()
    @StateObject private var libraryVM = LibraryViewModel()
    private let recordingStore = RecordingStore(modelContext: nil)
    @State private var selectedItem: SidebarItem? = .home
    @State private var selectedRecording: Recording?

    enum SidebarItem: String, CaseIterable {
        case home
        case library

        var label: String {
            switch self {
                case .home: return "Home"
                case .library: return "Library"
            }
        }

        var icon: String {
            switch self {
                case .home: return "music.note.house"
                case .library: return "music.note.list"
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } content: {
            contentArea
        } detail: {
            InspectorView(
                recording: selectedRecording,
                onSaveMetadata: { recording, title, artist, album in
                    Task {
                        try? await recordingStore.saveMetadataWithReembedding(
                            id: recording.id,
                            title: title,
                            artist: artist,
                            album: album
                        )
                    }
                }
            )
        }
        .navigationTitle("iHeard")
        .toolbar {
            if libraryVM.isSetupComplete {
                ToolbarItem(placement: .automatic) {
                    LibraryToolbarPicker(libraryVM: libraryVM)
                }
                ToolbarItem(placement: .automatic) {
                    OpenLibraryFolderButton(libraryVM: libraryVM)
                }
                ToolbarItem(placement: .primaryAction) {
                    MonitoringToolbarButton(
                        monitoringVM: monitoringVM,
                        libraryVM: libraryVM
                    )
                }
            } else {
                ToolbarItem(placement: .primaryAction) {
                    CreateLibraryButton(libraryVM: libraryVM)
                }
            }
        }
        .onAppear {
            setupViewModels()
        }
        .alert(
            "Error",
            isPresented: .init(
                get: { monitoringVM.showError || libraryVM.showError },
                set: {
                    if !$0 {
                        monitoringVM.showError = false
                        libraryVM.showError = false
                    }
                }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(
                monitoringVM.errorMessage ?? libraryVM.errorMessage
                    ?? "Unknown error"
            )
        }
    }

    private var sidebar: some View {
        List(selection: $selectedItem) {
            ForEach(SidebarItem.allCases, id: \.self) { item in
                Label(item.label, systemImage: item.icon)
                    .tag(item)
            }
        }
        .listStyle(.sidebar)
    }

    private var contentArea: some View {
        VStack(spacing: 0) {
            if monitoringVM.isMonitoring {
                MonitoringBannerView(monitoringVM: monitoringVM)

                Divider()
            }

            contentForItem(selectedItem ?? .home)
        }
    }

    @ViewBuilder
    private func contentForItem(_ item: SidebarItem) -> some View {
        switch item {
            case .home:
                HomeView(
                    monitoringVM: monitoringVM,
                    libraryVM: libraryVM,
                    recordingStore: recordingStore,
                    selectedRecording: $selectedRecording
                )
            case .library:
                RecordingsList(
                    libraryVM: libraryVM,
                    recordingStore: recordingStore,
                    selectedRecording: $selectedRecording
                )
        }
    }

    private func setupViewModels() {
        libraryVM.setup(with: modelContext)
        monitoringVM.setupNowPlayingObserver()

        recordingStore.updateContext(modelContext)

        monitoringVM.onRecordingComplete = { [recordingStore] info in
            recordingStore.saveRecording(info)
        }

        libraryVM.onFileStatesChanged = { [recordingStore] fileStates in
            Task { @MainActor in
                await recordingStore.reconcileRecordings(
                    from: fileStates,
                    currentLibraryID: libraryVM.currentLibrary?.id.uuidString
                )
            }
        }

        if let library = libraryVM.currentLibrary,
            let dir = library.resolvedDirectoryURL()
        {
            try? monitoringVM.setLibrary(
                identifier: library.id.uuidString,
                directoryURL: dir
            )
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Recording.self, inMemory: true)
}
