## Purpose

The Recording Metadata Embedding capability ensures that audio recordings written to `.m4a` files contain proper title, artist, and album metadata, both at capture time and when the user edits metadata in the Inspector. Metadata is read from and written to the file using Apple's AVFoundation framework, which maps common identifiers to the iTunes key space used by M4A files.

## Requirements

### Requirement: Metadata is embedded in recordings at capture time
The system SHALL embed title, artist, album, and artwork metadata captured from the Now Playing source into every `.m4a` recording file at the time of capture. A single `AudioEncoder` instance SHALL carry both the metadata items and the audio sample data through to file finalization. Artwork SHALL be embedded as a `commonIdentifierArtwork` `AVMetadataItem` when available.

#### Scenario: Fresh track recording includes metadata and artwork
- **WHEN** monitoring is active and a fresh track is detected with title "Bohemian Rhapsody", artist "Queen", album "A Night at the Opera", and artwork data present
- **THEN** the resulting `.m4a` file SHALL contain the `commonIdentifierTitle` tag "Bohemian Rhapsody", `commonIdentifierArtist` tag "Queen", `commonIdentifierAlbumName` tag "A Night at the Opera", and `commonIdentifierArtwork` tag with the image data

#### Scenario: Fresh track recording includes metadata without artwork
- **WHEN** monitoring is active and a fresh track is detected with title "Unknown Track" but no artwork data
- **THEN** the resulting `.m4a` file SHALL contain the `commonIdentifierTitle` tag "Unknown Track" and SHALL NOT contain an `commonIdentifierArtwork` tag

#### Scenario: Track with missing fields records partial metadata without artwork
- **WHEN** monitoring is active and a fresh track is detected with title "Unknown Track" but no artist, album, or artwork
- **THEN** the resulting `.m4a` file SHALL contain only the `commonIdentifierTitle` tag "Unknown Track" and SHALL NOT contain empty artist, album, or artwork tags

#### Scenario: Track with no metadata records cleanly
- **WHEN** monitoring is active and a fresh track is detected with no title, artist, album, or artwork
- **THEN** the system SHALL still produce a valid `.m4a` audio file with no metadata tags embedded

### Requirement: Metadata items use standard language tag
All `AVMutableMetadataItem` instances created for recordings SHALL set `extendedLanguageTag` to `"und"` to ensure proper indexing by media players. This applies to both the initial recording path and the Inspector re-embedding path.

#### Scenario: Metadata items have language tag during recording
- **WHEN** a recording is started with title and artist metadata
- **THEN** each `AVMutableMetadataItem` created for the file SHALL have `extendedLanguageTag` set to `"und"`

#### Scenario: Metadata items have language tag during Inspector save
- **WHEN** a user edits metadata in the Inspector and saves
- **THEN** each `AVMutableMetadataItem` written during re-embedding SHALL have `extendedLanguageTag` set to `"und"`

### Requirement: Recording list reads metadata from files
The `reconcileRecordings` function SHALL read title, artist, and album metadata from each `.m4a` file using `AVAsset` common metadata. The filename (without extension) SHALL be used as a fallback title only when no title tag exists in the file.

#### Scenario: File with metadata tags
- **WHEN** a `.m4a` file contains title "Bohemian Rhapsody", artist "Queen", and album "A Night at the Opera"
- **THEN** the recording entry SHALL display "Bohemian Rhapsody" as title, "Queen" as artist, and "A Night at the Opera" as album

#### Scenario: File with no metadata tags
- **WHEN** a `.m4a` file has no metadata tags and is named "unknown_track.m4a"
- **THEN** the recording entry SHALL display "unknown_track" as title, with nil artist and nil album

### Requirement: Inspector metadata save merges by commonKey, not identifier
When re-embedding metadata, the system SHALL filter existing metadata items by `commonKey` (not `identifier`) to avoid duplicates. M4A files use the iTunes key space (`itsk`) internally; existing items read from `commonMetadata` have iTunes identifiers (e.g., `itsk/%A9nam`) while new items created with common identifiers (e.g., `comn/title`) map to the same field. Merging by `identifier` would create duplicate tags. This merge behavior SHALL preserve existing artwork tags.

#### Scenario: Editing title preserves other tags and artwork without duplicates
- **WHEN** a `.m4a` file has existing genre, year, and artwork tags, and the user changes the title via the Inspector
- **THEN** the re-embedded file SHALL contain the updated title AND the original genre, year, and artwork tags, with no duplicate title tags

#### Scenario: Editing album leaves artist and artwork unchanged if not modified
- **WHEN** a `.m4a` file has existing artist and artwork tags, and the user changes only the album via the Inspector
- **THEN** the re-embedded file SHALL contain the updated album AND the original artist and artwork tags, with no duplicate album tags

#### Scenario: File with no existing metadata gets new tags
- **WHEN** a `.m4a` file has no existing metadata tags, and the user sets title via the Inspector
- **THEN** the re-embedded file SHALL contain only the title tag