# iHeard Developer Guide

## Project Structure

```
iHeard/
├── iHeardApp.swift              App entry point & SwiftData setup
├── iHeard.entitlements          Sandbox permissions
│
├── Models/                      SwiftData models (Recording, MusicLibrary, CaptureSource)
├── Services/                    Core services (capture, encoding, monitoring, session)
├── ViewModels/                  UI state managers (library, monitoring, recording store)
├── Views/                       SwiftUI views (content, home, recordings, inspector, settings)
├── Utilities/                   Filename generation & deduplication store
│
Vendor/
├── mediaremote-adapter.pl       MediaRemote bridge script
└── MediaRemoteAdapter.framework macOS 15.4+ compatibility helper
```

## Data Flow

```
System Audio → Core Audio Tap → CMSampleBuffer → AudioEncoder (buffer)
                                                    ↓
                                    mediaremote-adapter detects track change
                                                    ↓
                                    Full track → write to Pending/
                                    Partial track → discard
                                                    ↓
                                    FSEvents detects file → SwiftData record
                                                    ↓
                                    User confirms → move to Album/ directory
```

## Core Modules

- **AudioCaptureEngine** — Core Audio Process Tap + private aggregate device; delivers `CMSampleBuffer` to the session
- **AudioEncoder** — Memory-buffered ALAC encoder; flushes to `.m4a` on finalize
- **NowPlayingMonitor** — Spawns `mediaremote-adapter.pl` to stream now-playing metadata as JSON
- **MonitorSession** — State machine coordinating capture, encoding, and track transitions; writes to `Pending/`
- **RecordingStore** — SwiftData persistence, file reconciliation, confirm/discard, and metadata re-embedding
- **LibraryViewModel** — Manages `MusicLibrary` records and security-scoped directory bookmarks
- **PendingFolderWatcher** — FSEvents watcher for the `Pending/` folder

## Build

```bash
xcodebuild -project iHeard.xcodeproj -scheme iHeard -configuration Debug build
```

### Updating Vendor Framework

The pre-built `MediaRemoteAdapter.framework` in `Vendor/` is a universal binary (x86_64 + arm64). You only need to rebuild it if you want to update to a newer version:

```bash
git clone https://github.com/ungive/mediaremote-adapter.git /tmp/ma
cd /tmp/ma && mkdir build && cd build && cmake .. && cmake --build .
cp -R build/MediaRemoteAdapter.framework /path/to/iHeard/Vendor/
cp bin/mediaremote-adapter.pl /path/to/iHeard/Vendor/
```
