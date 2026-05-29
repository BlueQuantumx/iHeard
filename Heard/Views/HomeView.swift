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
            Image(systemName: info.isPlaying ? "play.circle.fill" : "pause.circle.fill")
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

                Text("Play audio from any app to see\nnow‑playing information here.")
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
            Text("最近录制")
                .font(.headline)

            if viewModel.recentRecordings.isEmpty {
                Text("暂无最近录制的歌曲")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.recentRecordings) { r in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                if !r.isConfirmed {
                                    if r.passedRetention {
                                        Image(systemName: "clock.badge.questionmark")
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                            .accessibilityLabel("待确认")
                                    } else {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.caption)
                                            .foregroundStyle(.red)
                                            .accessibilityLabel("录制不完整")
                                    }
                                }

                                Text(r.title ?? "Unknown Title")
                                    .font(.body)

                                if !r.passedRetention {
                                    Text("不完整")
                                        .font(.caption2)
                                        .foregroundStyle(.red)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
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
                            editingRecording = r
                            editingTitle = r.title ?? ""
                            editingArtist = r.artist ?? ""
                            editingAlbum = r.album ?? ""
                        }

                        if !r.isConfirmed {
                            HStack(spacing: 6) {
                                Button {
                                    viewModel.confirmRecording(id: r.id)
                                } label: {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                        .font(.title3)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("确认保存")
                                .help("确认保存")

                                Button {
                                    viewModel.discardRecording(id: r.id)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                        .font(.title3)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("丢弃录音")
                                .help("丢弃")
                            }
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green.opacity(0.5))
                                .font(.title3)
                                .accessibilityLabel("已保存")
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
        .sheet(item: $editingRecording) { rec in
            VStack(spacing: 16) {
                Text("编辑元数据")
                    .font(.headline)

                Form {
                    TextField("标题", text: $editingTitle)
                    TextField("艺术家", text: $editingArtist)
                    TextField("专辑", text: $editingAlbum)
                }
                .formStyle(.grouped)

                HStack(spacing: 12) {
                    Button("取消") {
                        editingRecording = nil
                    }
                    .keyboardShortcut(.escape)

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
