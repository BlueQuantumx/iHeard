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
                .frame(minWidth: 200, idealWidth: 220)

            Divider()

            mainContent
        }
        .onAppear {
            viewModel.setup(with: modelContext)
        }
        .alert("Error", isPresented: $viewModel.showError) {
            Button("OK") {}
        } message: {
            Text(viewModel.errorMessage ?? "Unknown error")
        }
        .frame(minWidth: 640, minHeight: 440)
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
        .safeAreaInset(edge: .top) {
            Text("Heard")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 4)
        }
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 20) {
                    RecordingControls(viewModel: viewModel)

                    if viewModel.isRecording || viewModel.currentTitle != nil {
                        NowPlayingDisplay(viewModel: viewModel)
                    }
                }
                .padding(24)
                .frame(maxWidth: 480)
            }
            .frame(maxWidth: .infinity)

            if let selected = selectedItem {
                Divider()
                    .padding(.horizontal, 16)

                contentForItem(selected)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(.windowBackground)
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
