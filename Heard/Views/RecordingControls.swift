import SwiftUI

struct RecordingControls: View {
    @ObservedObject var viewModel: RecordingViewModel
    @State private var indicatorVisible = true

    var body: some View {
        Group {
            if !viewModel.isSetupComplete {
                setupButton
            } else if viewModel.isRecording {
                recordingBar
            } else {
                readyBar
            }
        }
        .animation(.easeInOut(duration: 0.25), value: viewModel.isSetupComplete)
        .animation(.easeInOut(duration: 0.25), value: viewModel.isRecording)
    }

    private var setupButton: some View {
        Button {
            viewModel.selectOutputDirectory()
        } label: {
            Label("Choose Output Folder…", systemImage: "folder.badge.plus")
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
    }

    private var readyBar: some View {
        HStack(spacing: 10) {
            libraryPicker
                .frame(width: 140)

            Button {
                viewModel.startRecording()
            } label: {
                Label("Start Recording", systemImage: "record.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.red)

            if let dir = viewModel.outputDirectory, let lib = viewModel.currentLibrary {
                Label(
                    dir.appendingPathComponent(lib.folderName).lastPathComponent,
                    systemImage: "folder.fill"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
    }

    private var recordingBar: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(.red)
                .frame(width: 8, height: 8)
                .opacity(indicatorVisible ? 1 : 0.2)
                .animation(.easeInOut(duration: 0.6).repeatForever(), value: indicatorVisible)

            Text(formatDuration(viewModel.elapsedTime))
                .font(.system(.body, design: .monospaced))
                .monospacedDigit()
                .contentTransition(.numericText())

            if let fileName = viewModel.currentFileName {
                Text(fileName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 180)
            }

            if let lib = viewModel.currentLibrary {
                Text(lib.name)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
            }

            Button(role: .destructive) {
                viewModel.stopRecording()
            } label: {
                Label("Stop", systemImage: "stop.fill")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .onAppear { indicatorVisible = false }
    }

    private var libraryPicker: some View {
        Picker("Library", selection: Binding(
            get: { viewModel.currentLibrary?.id },
            set: { id in
                if let lib = viewModel.libraries.first(where: { $0.id == id }) {
                    viewModel.selectLibrary(lib)
                }
            }
        )) {
            if viewModel.currentLibrary == nil {
                Text("Select Library").tag(nil as UUID?)
            }
            ForEach(viewModel.libraries) { library in
                Text(library.name).tag(library.id as UUID?)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .controlSize(.small)
        .help("Recording library")
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
