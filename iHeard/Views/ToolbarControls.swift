import SwiftUI

struct ToolbarControls: View {
    @ObservedObject var monitoringVM: MonitoringViewModel
    @ObservedObject var libraryVM: LibraryViewModel
    @State private var indicatorVisible = true

    var body: some View {
        HStack(spacing: 12) {
            if !libraryVM.isSetupComplete {
                setupButton
            } else {
                monitoringButton
                libraryPicker
                    .frame(width: 150)
                openFolderButton

                if monitoringVM.isRecordingTrack {
                    recordingIndicator
                }
            }
        }
        .padding(.horizontal, 4)
        .controlSize(.small)
        .animation(.easeInOut(duration: 0.25), value: monitoringVM.isMonitoring)
        .animation(.easeInOut(duration: 0.25), value: monitoringVM.isRecordingTrack)
    }

    private var setupButton: some View {
        Button {
            libraryVM.createLibrary(name: "Library")
        } label: {
            Label("Create Library…", systemImage: "folder.badge.plus")
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
    }

    private var monitoringButton: some View {
        Group {
            if monitoringVM.isMonitoring {
                Button(role: .destructive) {
                    monitoringVM.stopRecording()
                } label: {
                    Label("Stop", systemImage: "stop.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .help("Stop monitoring")
            } else {
                Button {
                    monitoringVM.startMonitoring()
                } label: {
                    Label("Start Monitoring", systemImage: "record.circle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!libraryVM.isSetupComplete)
                .help(libraryVM.isSetupComplete ? "Start monitoring audio" : "Create a library first")
            }
        }
    }

    private var libraryPicker: some View {
        Picker("Library", selection: Binding(
            get: { libraryVM.currentLibrary?.id },
            set: { id in
                if let lib = libraryVM.libraries.first(where: { $0.id == id }) {
                    libraryVM.selectLibrary(lib)
                }
            }
        )) {
            if libraryVM.currentLibrary == nil {
                Text("Select Library").tag(nil as UUID?)
            }
            ForEach(libraryVM.libraries) { library in
                Text(library.name).tag(library.id as UUID?)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .help("Recording library")
    }

    private var openFolderButton: some View {
        Button {
            openLibraryFolder()
        } label: {
            Image(systemName: "folder")
        }
        .buttonStyle(.plain)
        .help("Open Library Folder")
        .disabled(libraryVM.currentLibrary == nil)
    }

    private var recordingIndicator: some View {
        HStack(spacing: 6) {
            Image(systemName: "record.circle.fill")
                .foregroundStyle(.red)
                .font(.caption)
                .opacity(indicatorVisible ? 1 : 0.3)
                .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: indicatorVisible)

            Text(formatDuration(monitoringVM.elapsedTime))
                .font(.system(.body, design: .monospaced))
                .monospacedDigit()
                .contentTransition(.numericText())

            if let fileName = monitoringVM.currentFileName {
                Text(fileName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 180)
            }
        }
        .onAppear { indicatorVisible = true }
    }

    private func openLibraryFolder() {
        guard let library = libraryVM.currentLibrary,
              let url = library.resolvedDirectoryURL() else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
