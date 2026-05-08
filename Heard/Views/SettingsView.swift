import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: RecordingViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)

                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.blue)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Output Folder")
                                    .font(.headline)

                                if let dir = viewModel.outputDirectory {
                                    Text(dir.path)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .truncationMode(.middle)
                                } else {
                                    Text("No folder selected")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            Button {
                                viewModel.selectOutputDirectory()
                            } label: {
                                Label(
                                    viewModel.outputDirectory != nil ? "Change…" : "Choose…",
                                    systemImage: "folder.badge.plus"
                                )
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .labelStyle(.titleOnly)
                        }

                        if viewModel.outputDirectory != nil {
                            Button("Open in Finder") {
                                if let dir = viewModel.outputDirectory {
                                    NSWorkspace.shared.open(dir)
                                }
                            }
                            .buttonStyle(.link)
                            .font(.caption)
                        }
                    }
                    .padding(8)
                }
                .padding(.horizontal)

                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("File Format", systemImage: "doc.badge.gearshape")
                            .font(.headline)
                        Text("Recordings are saved as Apple Lossless (.m4a) audio files.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
    }
}
