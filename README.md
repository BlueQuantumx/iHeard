# iHeard

> *Heard it once. Yours forever.*

A native macOS app that automatically captures system audio output and records it as Apple Lossless (ALAC) audio files. It automatically splits recordings by track and names them based on real-time now-playing metadata.

## Overview

iHeard listens to your Mac's system audio, detects track changes from apps like Apple Music or Spotify, and produces individual lossless `.m4a` files for each song. Recorded tracks are organized into libraries, with metadata and artwork preserved.

## Screenshots

![iHeard Home View](screenshot.png)

## Features

- **System Audio Capture** — Uses Core Audio Process Tap to capture all macOS system audio output
- **Lossless Recording** — Apple Lossless (ALAC) encoding for archival-quality audio
- **Automatic Track Splitting** — Detects track changes via now-playing metadata and splits recordings into separate files
- **Smart File Naming** — Files named automatically as `Artist - Title.m4a`
- **Metadata & Artwork** — Embeds title, artist, album, and artwork into output files
- **Library Management** — Organize recordings into multiple libraries with configurable folders
- **Album Grouping** — Tracks saved into album-based subdirectories; unknown albums go to a common folder
- **Complete-Only Saving** — Only saves tracks that started from the beginning and reached near the end
- **Deduplication** — Tracks a history of recorded songs to prevent duplicates
- **Manual Review** — Pending recordings are held in a review queue before being committed to the library
- **Inspector Panel** — Edit metadata and view technical details for any recording
- **Native SwiftUI UI** — Clean, modern macOS interface with split-view navigation

## Requirements

- macOS 14.2 or later
- Xcode 16.0+ (for building from source)
- System Audio Recording permission (granted on first use via TCC)

## Usage

1. Launch iHeard
2. Create a library via **Settings → Libraries** or the toolbar **Create Library** button
3. Select the library you want to record into
4. Click **Monitor** in the toolbar and grant System Audio Recording permission when prompted
5. Play music from any app (Apple Music, Spotify, browser, etc.)
6. iHeard automatically detects each track, starts recording from the beginning, and saves the file when the track ends
7. Review pending recordings in the Home view and confirm or discard them
8. Click **Stop** to end monitoring

## Architecture

| Module | Technology |
|--------|------------|
| Audio Capture | Core Audio Process Tap + Private Aggregate Device |
| Lossless Encoding | `AVAssetWriter` + `kAudioFormatAppleLossless` (16-bit) |
| Now Playing Detection | `mediaremote-adapter` (Perl + CoreFoundation) |
| Data Persistence | SwiftData |
| Deduplication | JSON-backed `RecordedTracksStore` (`.heard_recorded.json`) |
| UI Framework | SwiftUI + AppKit (for `NSOpenPanel` / `NSWorkspace`) |
| File Monitoring | FSEvents (`FSEventStream`) for pending folder tracking |
| Metadata Editing | `AVAssetExportSession` for re-embedding metadata |

## Building

### From Xcode

Open `iHeard.xcodeproj` in Xcode and build the `iHeard` scheme.

### From Command Line

```bash
xcodebuild -project iHeard.xcodeproj -scheme iHeard -configuration Debug build
```

## Development

See [`docs/dev.md`](docs/dev.md) for a detailed development guide.

## License

This project is licensed under the [MIT License](LICENSE).

The bundled `mediaremote-adapter.pl` and `MediaRemoteAdapter.framework` are third-party dependencies licensed under the BSD 3-Clause License by Jonas van den Berg. See the header comments in `Vendor/mediaremote-adapter.pl` for the full license text.
