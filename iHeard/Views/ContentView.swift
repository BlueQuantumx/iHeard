import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = RecordingViewModel()
    @State private var selectedItem: SidebarItem? = .home

    enum SidebarItem: String, CaseIterable {
        case home
        case library
        case settings

        var label: String {
            switch self {
            case .home: return "Home"
            case .library: return "Library"
            case .settings: return "Settings"
            }
        }

        var icon: String {
            switch self {
            case .home: return "music.note.house"
            case .library: return "music.note.list"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            detailContent
        }
        .navigationTitle("iHeard")
        .navigationSplitViewStyle(.prominentDetail)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                RecordingControls(viewModel: viewModel)
            }
        }
        .onAppear {
            viewModel.setup(with: modelContext)
        }
        .alert("Error", isPresented: $viewModel.showError) {
            Button("OK") {}
        } message: {
            Text(viewModel.errorMessage ?? "Unknown error")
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
//        .safeAreaInset(edge: .top, spacing: 0) {
//            VStack(alignment: .leading, spacing: 2) {
//                Image(systemName: "waveform")
//                    .font(.title)
//                    .foregroundStyle(.blue)
//
//                Text("iHeard")
//                    .font(.title2)
//                    .fontWeight(.bold)
//            }
//            .frame(maxWidth: .infinity, alignment: .leading)
//            .padding(.horizontal, 14)
//            .padding(.top, 16)
//            .padding(.bottom, 8)
//        }
    }

    private var detailContent: some View {
        VStack(spacing: 0) {
            if viewModel.isRecording || viewModel.currentTitle != nil {
                NowPlayingDisplay(viewModel: viewModel)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 4)

                Divider()
            }

            contentForItem(selectedItem ?? .home)
        }
    }

    @ViewBuilder
    private func contentForItem(_ item: SidebarItem) -> some View {
        switch item {
        case .home:
            HomeView(viewModel: viewModel)
        case .library:
            RecordingsList(viewModel: viewModel)
        case .settings:
            SettingsView(viewModel: viewModel)
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Recording.self, inMemory: true)
}
