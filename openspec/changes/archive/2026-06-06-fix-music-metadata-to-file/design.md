## Context

`MonitorSession.transform()` manages a state machine with two states: `.waiting` and `.recording`. When a fresh track is detected, `tryStartNewTrack()` creates an `AudioEncoder`, sets metadata (title/artist/album) on it, opens it, and stores it as `currentEncoder`. However, after `tryStartNewTrack()` returns `true`, `transform()` creates a **second** `AudioEncoder` without metadata, reassigns `currentEncoder` to it, and stores it in the `.recording` state. All audio samples are written to this second encoder, and `finalizeCurrentTrack` writes it to disk — producing a valid `.m4a` file with **no metadata tags**.

Additionally, `reembedMetadata` in `RecordingStore` uses `AVAssetExportSession` to re-encode an entire file when the user edits metadata. It replaces **all** metadata items, losing any tags not explicitly set. The two `makeMetadataItems` implementations are also inconsistent: `MonitorSession`'s version omits `extendedLanguageTag`, while `RecordingStore`'s version includes it.

## Goals / Non-Goals

**Goals:**
- Fix the dual-encoder bug so metadata captured from Now Playing is written to the `.m4a` file
- Harmonize `extendedLanguageTag` across both `makeMetadataItems` implementations
- Make `reembedMetadata` merge (not wipe) metadata when the user edits tags in the Inspector

**Non-Goals:**
- Adding artwork/cover art support (requires schema changes to the `Recording` model, Perl script changes, and UI work)
- Changing the audio encoding pipeline or file format
- Removing the `AVAssetExportSession`-based re-embedding approach (a lighter-weight alternative using `AVAssetWriter` for metadata-only passthrough is possible but out of scope)
- Refactoring duplicate code between `RecordingStore` and `RecordingViewModel`

## Decisions

**Decision 1: Remove encoder creation from `tryStartNewTrack`; create it in `transform()`**

The dual-encoder pattern is intentional and correct for concurrency: one encoder may still be finalizing (async) when the next track starts recording. The `.recording` state holds the active encoder, and `finalizeCurrentTrack` consumes it.

The bug is that TWO encoders are created during the SAME `.waiting` → `.recording` transition — one in `tryStartNewTrack` (with metadata) and another in `transform()` (without metadata). The second one overwrites `currentEncoder` and ends up in the `.recording` state.

**Fix:** `tryStartNewTrack` should only validate the track and generate the filename — no encoder. `transform()` creates exactly ONE encoder with metadata, opens it, and stores it in `.recording(info, encoder)`. The redundant second encoder creation (line 64) and `setupAudioEncoder()` call (line 65) are removed.

**Decision 2: Remove `currentEncoder` property; derive encoder from `trackState`**

The `currentEncoder` property duplicates information already held in the `.recording` state. Instead, `handleAudioSample` reads the encoder directly from `trackState` (when `.recording`), and `stopMonitoring`/`finalizeCurrentTrack` don't need to manually nil it out. This eliminates the separate property and all its assignments.

**Decision 3: Remove `setupAudioEncoder` method**

`setupAudioEncoder` is only called from the buggy second-encoder path. Since encoder creation is now inlined in `transform()`, the method is no longer needed.

**Decision 4: Add `extendedLanguageTag = "und"` to `MonitorSession.makeMetadataItems`**

Apple recommends setting `extendedLanguageTag` to `"und"` (undetermined) for metadata items so they are properly indexed by media players. `RecordingStore.makeMetadataItems` already does this; `MonitorSession.makeMetadataItems` should match.

**Decision 5: `reconcileRecordings` reads metadata from files**

Existing recordings are discovered via file-system scanning (`reconcileRecordings`), not through `onRecordingComplete`. Previously it used the filename as title with no artist/album. The fix adds a `readFileMetadata` helper that reads `commonMetadata` from each `.m4a` file using `AVAsset`, extracting title/artist/album tags. The filename is used as a fallback when no title tag exists.

**Decision 6: Merge metadata in `reembedMetadata` by `commonKey`, not `identifier`**

M4A files use the iTunes key space (`itsk`). Metadata items read from `commonMetadata` have iTunes identifiers (e.g., `itsk/%A9nam`), while items created via `.commonIdentifierTitle` have common identifiers (e.g., `comn/title`). Merging by `identifier` would cause duplicates because these are different keys for the same field. Instead, filter existing items by `commonKey` — skip any that match `.commonKeyTitle/Artist/AlbumName` — then append new items. This preserves other tags (genre, year, composer) while correctly replacing title/artist/album without duplicates.

**Decision 7: Use modern AVFoundation async APIs**

The deprecated sync APIs (`AVAsset(url:)`, `isReadable`, `commonMetadata`, `stringValue`, `export()` + `status` check) are replaced with their async counterparts (`AVURLAsset`, `load(.isReadable)`, `load(.commonMetadata)`, `load(.stringValue)`, `export(to:as:)`). This eliminates all deprecation warnings and is future-proof for macOS 26+.

## Risks / Trade-offs

- **`reembedMetadata` still re-encodes audio**: The `AVAssetExportSession` with `AVAssetExportPresetAppleM4A` is not a bit-perfect passthrough. For metadata-only edits, the quality impact is minimal since it's a single re-encode.

- **Existing recordings won't be retroactively fixed**: This change only affects new recordings and Inspector saves. Recordings already on disk without metadata will get their tags read when `reconcileRecordings` runs, so they appear in the UI, but the files themselves remain unchanged until the user edits them in the Inspector.
