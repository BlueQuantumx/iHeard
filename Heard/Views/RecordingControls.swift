import SwiftUI

struct RecordingControls: View {
    @ObservedObject var viewModel: RecordingViewModel
    @State private var indicatorVisible = true

    var body: some View {
        Group {
            if !viewModel.isSetupComplete {
                folderSetupView
            } else if viewModel.isRecording {
                recordingActiveView
            } else {
                readyView
            }
        }
        .padding(28)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .animation(.easeInOut(duration: 0.25), value: viewModel.isSetupComplete)
        .animation(.easeInOut(duration: 0.25), value: viewModel.isRecording)
    }

    private var folderSetupView: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.quaternary)
                    .frame(width: 64, height: 64)

                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                Text("Set Up Output Folder")
                    .font(.title3)
                    .fontWeight(.semibold)

                Text("Select a folder where Heard will save\nyour captured audio recordings.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                viewModel.selectOutputDirectory()
            } label: {
                Label("Choose Folder…", systemImage: "folder.badge.plus")
                    .frame(minWidth: 140)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 4)
        }
    }

    private var recordingActiveView: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                Circle()
                    .fill(.red)
                    .frame(width: 9, height: 9)
                    .opacity(indicatorVisible ? 1 : 0.2)
                    .animation(.easeInOut(duration: 0.6).repeatForever(), value: indicatorVisible)

                Text("Recording")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.red)
            }
            .onAppear { indicatorVisible = false }

            Text(formatDuration(viewModel.elapsedTime))
                .font(.system(size: 40, weight: .medium, design: .monospaced))
                .contentTransition(.numericText())
                .monospacedDigit()

            if let fileName = viewModel.currentFileName {
                VStack(spacing: 2) {
                    Text(fileName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if let title = viewModel.currentTitle {
                        Text(title)
                            .font(.body)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    }

                    if let artist = viewModel.currentArtist {
                        Text(artist)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)

                    Text("Waiting for audio…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button(role: .destructive) {
                viewModel.stopRecording()
            } label: {
                Label("Stop Recording", systemImage: "stop.fill")
                    .frame(minWidth: 130)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 4)
        }
    }

    private var readyView: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.red.opacity(0.12))
                    .frame(width: 72, height: 72)

                Image(systemName: "mic.fill")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(.red)
            }

            VStack(spacing: 2) {
                Text("Ready to Record")
                    .font(.title3)
                    .fontWeight(.semibold)

                if let dir = viewModel.outputDirectory {
                    Label(dir.lastPathComponent, systemImage: "folder.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 12) {
                Button {
                    viewModel.selectOutputDirectory()
                } label: {
                    Label("Change Folder", systemImage: "folder")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .help("Change output folder")

                Button {
                    viewModel.startRecording()
                } label: {
                    Label("Start Recording", systemImage: "record.circle.fill")
                        .frame(minWidth: 140)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.red)
            }
            .padding(.top, 4)
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
