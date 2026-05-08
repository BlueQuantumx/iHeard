import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = RecordingViewModel()
    @State private var selectedItem: SidebarItem?

    enum SidebarItem: String, CaseIterable {
        case library
        case settings

        var label: String {
            switch self {
            case .library: return "Library"
            case .settings: return "Settings"
            }
        }

        var icon: String {
            switch self {
            case .library: return "music.note.list"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(maxWidth: 220)

            Divider()

            mainContent
        }
        .frame(minWidth: 680, minHeight: 480)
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
            Section {
                ForEach(SidebarItem.allCases, id: \.self) { item in
                    Label(item.label, systemImage: item.icon)
                        .tag(item)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: "waveform")
                    .font(.title)
                    .foregroundStyle(.blue)

                Text("Heard")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .padding(.bottom, 8)
        }
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 16) {
                RecordingControls(viewModel: viewModel)

                if viewModel.isRecording || viewModel.currentTitle != nil {
                    NowPlayingDisplay(viewModel: viewModel)
                }
            }
            .padding(24)
            .frame(maxWidth: 480)

            if let selected = selectedItem {
                Divider()

                contentForItem(selected)
                    .background(.windowBackground)
            }
        }
    }

    @ViewBuilder
    private func contentForItem(_ item: SidebarItem) -> some View {
        switch item {
        case .library:
            RecordingsList()
        case .settings:
            SettingsView(viewModel: viewModel)
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Recording.self, inMemory: true)
}
