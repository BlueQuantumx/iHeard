## 1. Stream Artwork Acquisition

- [x] 1.1 Remove `--no-artwork` from `NowPlayingMonitor.start()` process arguments
- [x] 1.2 Add `artworkData: Data?` and `artworkMimeType: String?` fields to `NowPlayingInfo` struct
- [x] 1.3 Parse `artworkData` (base64 decode) and `artworkMimeType` in `NowPlayingMonitor.extractInfo(from:)`

## 2. UI Artwork Display

- [x] 2.1 Update `HomeView.artworkSection` to accept `NowPlayingInfo` parameter
- [x] 2.2 Display `NSImage` from `artworkData` when available, with 120×120pt rounded rectangle clipping
- [x] 2.3 Keep gradient placeholder with `music.note` icon as fallback when `artworkData` is nil

## 3. Recording Artwork Embedding

- [x] 3.1 Update `MonitorSession.makeMetadataItems` to accept optional `artworkData` and `artworkMimeType` parameters
- [x] 3.2 Create `AVMutableMetadataItem` with `.commonIdentifierArtwork` identifier when artwork data is present
- [x] 3.3 Pass artwork to `makeMetadataItems` in the `.waiting` → `.recording` transition (fresh track start)

## 4. Late Artwork Arrival Handling

- [x] 4.1 In `MonitorSession.transform`, detect when artwork arrives during `.recording` state (previous info had nil artwork, current has non-nil)
- [x] 4.2 Update encoder metadata via `encoder.setMetadata()` when late artwork is detected
- [x] 4.3 Ensure `AudioEncoder.setMetadata` replaces the full metadata array (not append) to avoid duplicate artwork items

## 5. Verification

- [x] 5.1 Build and run the app, verify artwork appears in Now Playing card when playing tracks with artwork
- [x] 5.2 Verify recordings contain artwork metadata (inspect `.m4a` file with AVAsset or external tool)
- [x] 5.3 Verify gradient placeholder appears when playing tracks without artwork
- [x] 5.4 Verify existing metadata (title/artist/album) continues to work correctly
