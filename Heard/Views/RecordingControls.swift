import SwiftUI

struct RecordingControls: View {
    @ObservedObject var viewModel: RecordingViewModel

    var body: some View {
        VStack(spacing: 16) {
            if !viewModel.isSetupComplete {
                folderSetupView
            } else if viewModel.isRecording {
                recordingActiveView
            } else {
                readyView
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var folderSetupView: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text("No Output Folder")
                .font(.headline)

            Text("Select where to save your recordings")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Choose Folder") {
                viewModel.selectOutputDirectory()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var recordingActiveView: some View {
        VStack(spacing: 16) {
            if viewModel.currentFileName != nil {
                recordingTrackView
            } else {
                waitingForTrackView
            }
        }
    }

    private var recordingTrackView: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.red)
                    .frame(width: 10, height: 10)
                    .opacity(viewModel.elapsedTime.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : 0)

                Text("Recording")
                    .font(.headline)
                    .foregroundStyle(.red)
            }

            Text(formatDuration(viewModel.elapsedTime))
                .font(.system(size: 32, weight: .medium, design: .monospaced))

            if let fileName = viewModel.currentFileName {
                Text(fileName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Button(role: .destructive) {
                viewModel.stopRecording()
            } label: {
                Label("Stop Recording", systemImage: "stop.fill")
                    .frame(minWidth: 120)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var waitingForTrackView: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.yellow)
                    .frame(width: 10, height: 10)

                Text("Waiting for Next Track")
                    .font(.headline)
                    .foregroundStyle(.yellow)
            }

            ProgressView()
                .scaleEffect(0.8)

            Text("Monitoring playback...")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Recording will start from the beginning of the next track")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Text(formatDuration(viewModel.elapsedTime))
                    .font(.system(size: 20, design: .monospaced))
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    viewModel.stopRecording()
                } label: {
                    Label("Stop", systemImage: "stop.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private var readyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "mic.badge.plus")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text("Ready to Record")
                .font(.headline)

            if let dir = viewModel.outputDirectory {
                Text(dir.lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    viewModel.selectOutputDirectory()
                } label: {
                    Label("Change Folder", systemImage: "folder")
                }

                Button {
                    viewModel.startRecording()
                } label: {
                    Label("Start Recording", systemImage: "record.circle")
                        .frame(minWidth: 120)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
