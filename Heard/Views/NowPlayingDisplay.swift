import SwiftUI

struct NowPlayingDisplay: View {
    @ObservedObject var viewModel: RecordingViewModel

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note.list")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
                .frame(width: 60, height: 60)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

            if let title = viewModel.currentTitle {
                Text(title)
                    .font(.title3)
                    .fontWeight(.medium)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            } else {
                Text("No Track Detected")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            if let artist = viewModel.currentArtist {
                Text(artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let album = viewModel.currentAlbum {
                Text(album)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            if viewModel.currentTitle == nil && viewModel.isRecording {
                ProgressView()
                    .scaleEffect(0.8)
                Text("Waiting for media playback...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
