## Why

Title, artist, and album metadata captured from the macOS Now Playing source is never written to the output `.m4a` files. A bug in `MonitorSession` creates two `AudioEncoder` instances — metadata is set on one, but audio data and file finalization use the other. Every recording is silently missing its ID3/MP4 tags. The recording list also uses filenames as titles instead of reading metadata from files, and the Inspector metadata save path destructively replaces all tags instead of merging them. M4A metadata uses the iTunes key space internally; merging by `identifier` creates duplicates because common and iTunes identifiers differ for the same field.

## What Changes

- Fix encoder creation in `MonitorSession`: move encoder instantiation + metadata setup out of `tryStartNewTrack` and into `transform()`, so exactly one encoder (with metadata) is created per `.recording` transition
- Remove `currentEncoder` property — derive the active encoder from `trackState` to eliminate duplicated state
- Ensure `extendedLanguageTag` is consistently set on all `AVMutableMetadataItem` instances
- `reconcileRecordings` reads title/artist/album from `.m4a` file metadata (via `commonMetadata`) instead of using filenames
- `reembedMetadata` merges new metadata with existing tags by `commonKey` (not `identifier`) to avoid duplicates from iTunes vs common key-space mismatch
- Migrate all AVFoundation metadata APIs to modern async equivalents (`AVURLAsset`, `load()`, `export(to:as:)`)
- Remove the unused `setupAudioEncoder` method

## Capabilities

### New Capabilities
- `recording-metadata-embedding`: Audio recordings written to `.m4a` files always include the title, artist, and album metadata captured from the Now Playing source at the time of recording. The recording list reads metadata from files rather than using filenames.

### Modified Capabilities
<!-- None — existing specs cover UI concerns, not the encoder/metadata pipeline -->

## Impact

- `iHeard/Services/MonitorSession.swift` — fix dual-encoder bug in `transform()` and `tryStartNewTrack()`, remove `currentEncoder`, harmonize `extendedLanguageTag` on `makeMetadataItems`
- `iHeard/ViewModels/RecordingStore.swift` — update `reembedMetadata` to merge by `commonKey`, add `readFileMetadata` helper, make `reconcileRecordings` async, migrate to modern AVFoundation APIs
- `iHeard/Services/AudioEncoder.swift` — no structural changes; metadata flows through `writer.metadata` correctly
- `iHeard/Views/ContentView.swift` — wrap `reconcileRecordings` call in `Task`
- `iHeard/Views/HomeView.swift` — fix unused variable warning