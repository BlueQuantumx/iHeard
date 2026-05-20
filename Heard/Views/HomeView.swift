import SwiftUI
import AppKit

struct HomeView: View {
    @ObservedObject var viewModel: RecordingViewModel
    @State private var editingRecording: RecordingViewModel.RecentRecording?
    @State private var editingTitle: String = ""
    @State private var editingArtist: String = ""
    @State private var editingAlbum: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let info = viewModel.displayInfo, info.title != nil || info.artist != nil {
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
            artworkSection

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
                    elapsed: viewModel.displayElapsed,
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

    private var artworkSection: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        colors: [.purple.opacity(0.6), .indigo.opacity(0.4), .blue.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 120, height: 120)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)

            Image(systemName: "music.note")
                .font(.system(size: 40, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    private func progressSection(elapsed: TimeInterval, duration: TimeInterval) -> some View {
        VStack(spacing: 8) {
            ProgressView(value: min(elapsed, duration), total: duration)
                .progressViewStyle(.linear)
                .tint(.primary)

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
            Circle()
                .fill(info.isPlaying ? .green : .orange)
                .frame(width: 7, height: 7)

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

                Text("Play audio from any app to see\nnow‑playing information here.")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var recentRecordingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近录制")
                .font(.headline)

            if viewModel.recentRecordings.isEmpty {
                Text("暂无最近录制的歌曲")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.recentRecordings) { r in
                    Button {
                        editingRecording = r
                        editingTitle = r.title ?? ""
                        editingArtist = r.artist ?? ""
                        editingAlbum = r.album ?? ""
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(r.title ?? "Unknown Title")
                                .font(.body)

                            HStack {
                                if let artist = r.artist {
                                    Text(artist)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text(formatDate(r.startedAt))
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    Divider()
                }
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: 680)
        .sheet(item: $editingRecording) { rec in
            VStack(spacing: 12) {
                Text("编辑元数据")
                    .font(.headline)

                TextField("标题", text: $editingTitle)
                TextField("艺术家", text: $editingArtist)
                TextField("专辑", text: $editingAlbum)

                HStack {
                    Button("取消") {
                        editingRecording = nil
                    }
                    Spacer()
                    Button("保存") {
                        viewModel.updateRecentRecording(
                            id: rec.id,
                            title: editingTitle.isEmpty ? nil : editingTitle,
                            artist: editingArtist.isEmpty ? nil : editingArtist,
                            album: editingAlbum.isEmpty ? nil : editingAlbum
                        )
                        editingRecording = nil
                    }
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 8)
            }
            .padding(20)
            .frame(minWidth: 360)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func appDisplayName(for bundleId: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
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
