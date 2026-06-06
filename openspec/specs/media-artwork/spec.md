## Purpose

The Media Artwork capability handles acquiring album artwork from the MediaRemote stream, displaying it in the Now Playing card, and embedding it into `.m4a` recording files. It covers artwork reception from the system media framework, UI rendering with fallback, and metadata persistence through the recording lifecycle including late arrival handling.

## Requirements

### Requirement: MediaRemote stream includes artwork data
The system SHALL receive artwork data from the MediaRemote stream by omitting the `--no-artwork` option. The stream payload MAY contain `artworkData` (base64-encoded image bytes) and `artworkMimeType` (MIME type string) keys.

#### Scenario: Stream sends artwork for current track
- **WHEN** the MediaRemote stream emits a payload containing `artworkData` with a valid base64 string and `artworkMimeType` with "image/jpeg"
- **THEN** the system SHALL decode the base64 data into `Data` and expose both fields through `NowPlayingInfo`

#### Scenario: Stream omits artwork for current track
- **WHEN** the MediaRemote stream emits a payload with no `artworkData` key
- **THEN** `NowPlayingInfo.artworkData` SHALL be `nil` and the system SHALL continue operating normally

#### Scenario: Invalid base64 in artworkData
- **WHEN** the MediaRemote stream emits a payload containing `artworkData` with an invalid base64 string
- **THEN** `NowPlayingInfo.artworkData` SHALL be `nil` and the system SHALL not crash

### Requirement: Now Playing card displays actual artwork
The Now Playing card on the Home view SHALL display the actual artwork image when `NowPlayingInfo.artworkData` is available. When artwork is unavailable, it SHALL fall back to the existing gradient placeholder with the music note icon.

#### Scenario: Track has artwork
- **WHEN** `NowPlayingInfo` contains `artworkData` with a valid JPEG image
- **THEN** the Now Playing card SHALL display a 120×120pt image using the artwork data

#### Scenario: Track has no artwork
- **WHEN** `NowPlayingInfo` contains `artworkData` equal to `nil`
- **THEN** the Now Playing card SHALL display the existing gradient placeholder (purple-to-blue gradient with `music.note` SF Symbol)

### Requirement: Artwork metadata is embedded in recordings at capture time
When a fresh track is detected and recording begins, the system SHALL embed artwork as an `AVMetadataItem` with identifier `commonIdentifierArtwork` into the `.m4a` file if artwork is available at the time of finalization.

#### Scenario: Fresh track has artwork at start
- **WHEN** a fresh track is detected with title "Bohemian Rhapsody" and artwork data is present in `NowPlayingInfo`
- **THEN** the resulting `.m4a` file SHALL contain a `commonIdentifierArtwork` tag with the artwork image data

#### Scenario: Fresh track has no artwork
- **WHEN** a fresh track is detected with no artwork data
- **THEN** the resulting `.m4a` file SHALL NOT contain a `commonIdentifierArtwork` tag

### Requirement: Late artwork arrival updates encoder metadata
If artwork arrives after recording has started (i.e., during the `.recording` state), the system SHALL update the encoder's metadata to include the artwork before the file is finalized.

#### Scenario: Artwork arrives mid-recording
- **WHEN** a track has been recording for 5 seconds and the MediaRemote stream diff includes `artworkData` for the first time
- **THEN** the encoder metadata SHALL be updated to include the artwork item
- **AND** the finalized `.m4a` file SHALL contain the artwork tag
