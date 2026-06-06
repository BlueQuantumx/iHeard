## MODIFIED Requirements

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
