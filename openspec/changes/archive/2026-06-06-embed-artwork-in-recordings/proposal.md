## Why

Currently, iHeard records audio from system playback and embeds title/artist/album metadata into `.m4a` files, but it discards album artwork from the MediaRemote stream (`--no-artwork`). This means recordings lack cover art, and the Now Playing card shows only a static gradient placeholder. Adding artwork support improves the user experience by displaying actual album covers during playback and preserving them in saved recordings.

## What Changes

- Remove `--no-artwork` flag from the MediaRemote stream command to receive artwork data via the existing JSON diff stream
- Parse base64-encoded `artworkData` and `artworkMimeType` from MediaRemote payloads into `NowPlayingInfo`
- Display artwork in the Now Playing card on the Home view, falling back to the existing gradient placeholder when unavailable
- Embed artwork as `AVMetadataItem` with identifier `.commonIdentifierArtwork` into `.m4a` recordings at capture time
- Update artwork metadata in the encoder if it arrives mid-recording (MediaRemote diff behavior)
- Preserve existing artwork during Inspector metadata re-embedding (merge existing metadata by `commonKey`)

## Capabilities

### New Capabilities
- `media-artwork`: Covers acquiring artwork from the MediaRemote stream, displaying it in the Now Playing card, and embedding it into recording files. Includes handling of delayed artwork arrival (MediaRemote may send artwork after track info) and graceful fallback when no artwork is available.

### Modified Capabilities
- `recording-metadata-embedding`: Extends the metadata embedding requirement to include artwork. Recordings SHALL embed artwork as a `commonIdentifierArtwork` `AVMetadataItem` when available, in addition to title/artist/album. The requirement for preserving existing metadata during Inspector re-embedding SHALL also cover artwork (i.e., existing artwork tags are preserved when editing title/artist/album).
- `now-playing-view`: Updates the artwork placeholder requirement. The Now Playing card SHALL display actual artwork when available (from `NowPlayingInfo.artworkData`) instead of always showing the gradient placeholder. The placeholder SHALL only appear when no artwork data is present.

## Impact

- `NowPlayingMonitor.swift`: Remove `--no-artwork` from stream args, parse artwork fields from JSON
- `NowPlayingInfo` struct: Add `artworkData: Data?` and `artworkMimeType: String?`
- `MonitorSession.swift`: Pass artwork to `makeMetadataItems`, update encoder metadata when artwork arrives mid-recording
- `AudioEncoder.swift`: No changes needed (already supports generic `AVMetadataItem` array via `setMetadata`)
- `HomeView.swift`: Update `artworkSection` to display `NSImage` from artwork data with fallback
- `RecordingStore.swift`: Existing re-embedding logic already preserves non-overlapping metadata items by `commonKey`, so artwork from capture will survive Inspector edits (no code change needed, but behavior is now relevant)
- No new dependencies
