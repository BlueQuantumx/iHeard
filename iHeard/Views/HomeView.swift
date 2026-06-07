import AppKit
import SwiftUI

struct HomeView: View {
    @ObservedObject var monitoringVM: MonitoringViewModel
    @ObservedObject var libraryVM: LibraryViewModel
    @ObservedObject var recordingStore: RecordingStore
    @Binding var selectedRecording: Recording?
    @State private var showClearAllConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let info = monitoringVM.displayInfo,
                    info.title != nil || info.artist != nil
                {
                    nowPlayingCard(info)
                } else {
                    emptyState
                }

                recentRecordingsSection
            }
            .padding(24)
        }
    }

    private func nowPlayingCard(_ info: NowPlayingInfo) -> some View {
        VStack(spacing: 24) {
            artworkSection(info)

            VStack(spacing: 6) {
                Text(info.title ?? "Unknown Title")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                HStack(spacing: 4) {
                    if let artist = info.artist {
                        Text(artist)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    if info.artist != nil, info.album != nil {
                        Text("·")
                            .foregroundStyle(.tertiary)
                    }

                    if let album = info.album {
                        Text(album)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            if let duration = info.duration, duration > 0 {
                progressSection(
                    elapsed: monitoringVM.displayElapsed,
                    duration: duration
                )
            }

            Divider()
                .frame(maxWidth: 200)

            metaSection(info)
        }
        .padding(40)
        .frame(maxWidth: 480)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func artworkSection(_ info: NowPlayingInfo) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        colors: [
                            .purple.opacity(0.6), .indigo.opacity(0.4),
                            .blue.opacity(0.3),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 120, height: 120)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)

            if let data = info.artworkData,
                let nsImage = NSImage(data: data)
            {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private func progressSection(elapsed: TimeInterval, duration: TimeInterval)
        -> some View
    {
        VStack(spacing: 8) {
            ProgressView(value: min(elapsed, duration), total: duration)
                .progressViewStyle(.linear)
                .tint(.accentColor)

            HStack {
                Text(formatTime(elapsed))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                Spacer()

                Text("-\(formatTime(max(duration - elapsed, 0)))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
        }
    }

    private func metaSection(_ info: NowPlayingInfo) -> some View {
        HStack(spacing: 8) {
            Image(
                systemName: info.isPlaying
                    ? "play.circle.fill" : "pause.circle.fill"
            )
            .foregroundStyle(info.isPlaying ? .green : .orange)
            .font(.caption)

            Text(info.isPlaying ? "Now Playing" : "Paused")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            if let bundleId = info.bundleIdentifier {
                HStack(spacing: 4) {
                    Image(systemName: "app.dashed")
                        .font(.system(size: 10))
                    Text(appDisplayName(for: bundleId))
                        .font(.caption)
                }
                .foregroundStyle(.tertiary)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.quaternary)
                    .frame(width: 72, height: 72)

                Image(systemName: "music.quarternote.3")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                Text("No Music Playing")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(
                    "Play audio from any app to see\nnow-playing information here."
                )
                .font(.callout)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 60)
        .frame(maxWidth: .infinity)
    }

    private var recentRecordingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Recordings")
                    .font(.headline)

                Spacer()

                if recordingStore.recentRecordings.count > 0 {
                    Text("\(recordingStore.recentRecordings.count)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            .quaternary,
                            in: RoundedRectangle(cornerRadius: 5)
                        )

                    Button {
                        showClearAllConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear All")
                    .help("Clear All")
                }
            }

            if recordingStore.recentRecordings.isEmpty {
                ContentUnavailableView(
                    "No Recent Recordings",
                    systemImage: "waveform",
                    description: Text("Captured audio will appear here.")
                )
            } else {
                ForEach(recordingStore.recentRecordings) { r in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                if !r.isConfirmed {
                                    if r.passedRetention {
                                        Image(
                                            systemName:
                                                "clock.badge.questionmark"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                        .accessibilityLabel(
                                            "Pending confirmation"
                                        )
                                    } else {
                                        Image(
                                            systemName:
                                                "exclamationmark.triangle.fill"
                                        )
                                        .font(.caption)
                                        .foregroundStyle(.red)
                                        .accessibilityLabel(
                                            "Incomplete recording"
                                        )
                                    }
                                }

                                Text(r.title ?? "Unknown Title")
                                    .font(.body)

                                if !r.passedRetention {
                                    Text("Incomplete")
                                        .font(.caption2)
                                        .foregroundStyle(.red)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(
                                            .red.opacity(0.1),
                                            in: RoundedRectangle(
                                                cornerRadius: 4
                                            )
                                        )
                                }
                            }

                            HStack(spacing: 8) {
                                if let artist = r.artist {
                                    Text(artist)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                if r.artist != nil {
                                    Text("·")
                                        .foregroundStyle(.tertiary)
                                        .font(.caption)
                                }

                                Text(formatDate(r.startedAt))
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectRecentRecording(r)
                        }

                        if !r.isConfirmed {
                            HStack(spacing: 6) {
                                Button {
                                    recordingStore.confirmRecording(
                                        id: r.id,
                                        session: monitoringVM.recordingSession
                                    )
                                    if selectedRecording?.id == r.persistentID {
                                        selectedRecording = nil
                                    }
                                } label: {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                        .font(.title3)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Confirm save")
                                .help("Confirm save")

                                Button {
                                    recordingStore.discardRecording(id: r.id)
                                    if selectedRecording?.id == r.persistentID {
                                        selectedRecording = nil
                                    }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                        .font(.title3)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Discard recording")
                                .help("Discard")
                            }
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green.opacity(0.5))
                                .font(.title3)
                                .accessibilityLabel("Saved")
                        }
                    }
                    .padding(.vertical, 8)

                    Divider()
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: 680)
        .confirmationDialog(
            "Clear all recent recordings?",
            isPresented: $showClearAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Clear All", role: .destructive) {
                recordingStore.clearAllRecentRecordings()
                if let current = selectedRecording,
                    recordingStore.fetchRecording(id: current.id) == nil
                {
                    selectedRecording = nil
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This will delete all pending recordings in the list. This action cannot be undone."
            )
        }
    }

    private func selectRecentRecording(_ r: RecordingStore.RecentRecording) {
        guard let persistentID = r.persistentID,
            let recording = recordingStore.fetchRecording(id: persistentID)
        else { return }
        selectedRecording = recording
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func appDisplayName(for bundleId: String) -> String {
        guard
            let url = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: bundleId
            )
        else {
            return bundleId
        }
        let name = FileManager.default.displayName(atPath: url.path)
        if name.hasSuffix(".app") {
            return String(name.dropLast(4))
        }
        return name
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
