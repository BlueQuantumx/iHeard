## 1. Fix encoder creation in MonitorSession

- [x] 1.1 Remove `AudioEncoder` creation from `tryStartNewTrack` — keep only validation and filename generation
- [x] 1.2 In `transform()` `.waiting` case, create ONE `AudioEncoder` with metadata, open it, and return `.recording(info, encoder)`
- [x] 1.3 Remove the `currentEncoder` property — derive encoder from `trackState` in `handleAudioSample`
- [x] 1.4 Remove the now-unused `setupAudioEncoder` method
- [x] 1.5 Build and verify no compilation errors

## 2. Harmonize extendedLanguageTag

- [x] 2.1 In `MonitorSession.makeMetadataItems`, add `item.extendedLanguageTag = "und"`
- [x] 2.2 Build and verify

## 3. Read metadata in reconcileRecordings

- [x] 3.1 Add `readFileMetadata(from:)` async static helper that reads title/artist/album from a file via `AVURLAsset` and `load(.commonMetadata)`
- [x] 3.2 Update `reconcileRecordings` to async, pre-load metadata for all files, then use it in the reconciliation loop
- [x] 3.3 Update `ContentView` call site to use `Task { await ... }`
- [x] 3.4 Build and verify

## 4. Fix reembedMetadata to merge by commonKey

- [x] 4.1 In `reembedMetadata`, filter existing items by `commonKey` (skip `.commonKeyTitle/Artist/AlbumName`), then append new items — avoids duplicates from iTunes vs common identifier mismatch
- [x] 4.2 Migrate to modern AVFoundation async APIs: `AVURLAsset`, `load(.isReadable)`, `load(.commonMetadata)`, `load(.stringValue)`, `export(to:as:)`
- [x] 4.3 Build and verify

## 5. Fix build warnings

- [x] 5.1 `HomeView.swift`: fix unused `artist` binding — `if let artist = ...` → `if r.artist != nil`
- [x] 5.2 `RecordingViewModel.swift`: remove unused `fileManager` variable
- [x] 5.3 Verify zero warnings in xcodebuild