import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = RecordingViewModel()

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            detail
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
        List {
            NavigationLink {
                RecordingsList()
            } label: {
                Label("Library", systemImage: "music.note.list")
            }

            NavigationLink {
                SettingsView(viewModel: viewModel)
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Heard")
    }

    private var detail: some View {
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
        .background(.windowBackground)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Recording.self, inMemory: true)
}
