import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: RecordingViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "gearshape")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
                .frame(width: 60, height: 60)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

            Text("Output Folder")
                .font(.headline)

            if let dir = viewModel.outputDirectory {
                HStack {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(.blue)
                    Text(dir.path)
                        .font(.caption)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
                .padding(.horizontal)
            } else {
                Text("No folder selected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                viewModel.selectOutputDirectory()
            } label: {
                Label(
                    viewModel.outputDirectory != nil ? "Change Folder" : "Choose Folder",
                    systemImage: "folder.badge.plus"
                )
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
