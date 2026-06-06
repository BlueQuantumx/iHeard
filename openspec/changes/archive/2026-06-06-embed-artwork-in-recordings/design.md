## Context

iHeard monitors system audio playback via the MediaRemote framework through a Perl adapter (`mediaremote-adapter.pl`). The adapter's `stream` mode emits JSON diff payloads containing track metadata including `artworkData` (base64) and `artworkMimeType`. Currently, the app passes `--no-artwork` to avoid the ~hundreds-of-KB base64 overhead per update, and the `NowPlayingInfo` struct does not include artwork fields. The `HomeView` displays a static gradient placeholder instead of actual artwork. The `AudioEncoder` already supports generic `AVMetadataItem` arrays, so artwork embedding only requires constructing the right metadata items.

The challenge is that MediaRemote may send track info before artwork (especially in diff mode), so the encoder might start writing before artwork arrives. The system must handle late artwork arrival gracefully.

## Goals / Non-Goals

**Goals:**
- Stream artwork from MediaRemote without overwhelming the system with base64 data
- Display actual artwork in the Now Playing card with a graceful fallback
- Embed artwork into `.m4a` recordings at capture time
- Preserve artwork when users edit metadata via the Inspector (re-embedding)

**Non-Goals:**
- Caching artwork to disk or memory for reuse across tracks
- Fetching artwork from external sources (e.g., iTunes API, MusicBrainz) when MediaRemote doesn't provide it
- Changing the recording format from `.m4a` to something else
- Modifying the MediaRemote adapter itself

## Decisions

### Decision: Remove `--no-artwork` and parse from stream (not a separate `get` call)
**Rationale**: The stream already emits artwork as part of the JSON diff. While this adds per-update overhead, the diff behavior means artwork is typically sent once per track change, not continuously. A separate `get` call would introduce process spawning complexity and race conditions with track transitions. The existing `parseLine` → `extractInfo` pipeline can be extended with minimal code.
**Alternative considered**: Spawn a one-off `get` when a fresh track starts. Rejected because track transitions are fast and `get` might return stale or miss data.

### Decision: Add `artworkData: Data?` and `artworkMimeType: String?` to `NowPlayingInfo`
**Rationale**: `NowPlayingInfo` is the single source of truth for the current track. Artwork belongs here since it's track metadata. Using `Data?` avoids forcing callers to handle base64 decoding.
**Alternative considered**: Store artwork separately in a dictionary keyed by track identifier. Rejected because it adds complexity and `NowPlayingInfo` is already passed through the system.

### Decision: Set encoder metadata once at track start; update if artwork arrives later
**Rationale**: `AVAssetWriter.metadata` can be set before `startWriting()`. In the current `AudioEncoder` design, `setMetadata` is called before any samples are written, and `writeToFile` applies it to the writer before the session starts. If artwork arrives mid-recording (after `open()` but before `close()`), we update `metadataItems` via `setMetadata()` again.
**Alternative considered**: Buffer artwork and only write metadata at `writeToFile` time. Rejected because it doesn't handle the case where we want to display artwork in the UI immediately.

### Decision: Use `NSImage(data:)` for SwiftUI display on macOS
**Rationale**: The app is macOS-only. `NSImage` is the native AppKit type and works directly with SwiftUI's `Image(nsImage:)` initializer. No bridging to `UIImage` needed.

### Decision: Preserve existing artwork during Inspector re-embedding via existing merge logic
**Rationale**: `RecordingStore.reembedMetadata` already merges existing metadata by `commonKey`, filtering out only title/artist/album. Artwork uses `commonKeyArtwork`, which is not in the override set, so existing artwork items are preserved automatically. No code change needed, but the behavior is now relied upon.

## Risks / Trade-offs

- **[Risk] Memory pressure from large artwork in diff stream** → Mitigation: Artwork is typically sent once per track. `NowPlayingInfo` holds one `Data?` at a time. If memory becomes an issue, we could re-add `--no-artwork` and use a separate `get` call.
- **[Risk] Base64 decoding overhead on every diff update** → Mitigation: `extractInfo` only decodes when `artworkData` key is present in the payload. Most diffs don't include it.
- **[Risk] Artwork arrives after recording starts, causing missed embedding** → Mitigation: `MonitorSession.transform` detects when artwork arrives during `.recording` state and updates encoder metadata. If artwork never arrives, the file simply has no artwork (acceptable fallback).
- **[Risk] Invalid base64 or malformed image data** → Mitigation: `Data(base64Encoded:)` returns `nil` on failure, which propagates as `artworkData: nil` and triggers the fallback behavior.

## Migration Plan

No migration needed. This is a pure additive change. Existing recordings without artwork continue to work. The Inspector re-embedding behavior is unchanged.

## Open Questions

- Should we add artwork display to the Recent Recordings list or Inspector panel? (Out of scope for this change, but a natural follow-up.)
- Should we limit artwork size before embedding (e.g., downscale large images)? MediaRemote typically provides reasonably-sized artwork, but this is unverified.
