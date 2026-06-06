## Purpose

The Now Playing View displays current system audio playback information and recent recording activity on the Home screen, following Apple HIG card layout conventions.

## Requirements

### Requirement: Now Playing card displays current system audio info
The Home view SHALL display a prominent Now Playing card when system audio is detected. The card SHALL show: artwork image (or placeholder if unavailable), track title, artist name, album name, playback progress bar with elapsed/remaining time, and source application name. All text SHALL be in English.

#### Scenario: Audio is playing from an app with artwork
- **WHEN** system audio is detected with title "Bohemian Rhapsody", artist "Queen", album "A Night at the Opera", duration 354s, elapsed 120s, from "Music" app, and artwork data is available
- **THEN** the Now Playing card SHALL display the artwork image, title, artist, album, a progress bar at ~34%, elapsed time "2:00", remaining time "-3:54", and source app "Music"

#### Scenario: Audio is playing from an app without artwork
- **WHEN** system audio is detected with title "Bohemian Rhapsody", artist "Queen", album "A Night at the Opera", duration 354s, elapsed 120s, from "Music" app, but no artwork data is available
- **THEN** the Now Playing card SHALL display the gradient artwork placeholder, title, artist, album, a progress bar at ~34%, elapsed time "2:00", remaining time "-3:54", and source app "Music"

#### Scenario: Audio info has missing fields
- **WHEN** system audio is detected with title "Unknown Track" but no artist or album
- **THEN** the card SHALL display the title and omit the artist and album fields without showing placeholder text

#### Scenario: No audio is detected
- **WHEN** no system audio is playing or no metadata is available
- **THEN** the Home view SHALL display an empty state with a music note icon, "No Music Playing" headline, and descriptive subtitle "Play audio from any app to see now-playing information here."

### Requirement: Now Playing card follows Apple HIG visual design
The Now Playing card SHALL use `.regularMaterial` background with rounded corners (16pt radius), centered layout with max width 480pt, and proper spacing following Apple's card design patterns. The artwork area SHALL be a 120×120pt rounded rectangle. When artwork is available, it SHALL display the actual image. When artwork is unavailable, it SHALL display a gradient fill with a music note SF Symbol.

#### Scenario: Card renders with material background
- **WHEN** the Now Playing card is displayed
- **THEN** it SHALL have a `.regularMaterial` background, 16pt corner radius, 40pt internal padding, and be centered horizontally with max width 480pt

#### Scenario: Artwork renders when available
- **WHEN** artwork data is present for the current track
- **THEN** a 120×120pt rounded rectangle SHALL display the actual artwork image, clipped to the rounded rectangle bounds

#### Scenario: Artwork placeholder renders when unavailable
- **WHEN** no artwork is available for the current track
- **THEN** a 120×120pt rounded rectangle SHALL be displayed with a purple-to-blue gradient and a white `music.note` SF Symbol centered inside

### Requirement: Recent Recordings section on Home view
The Home view SHALL display a "Recent Recordings" section below the Now Playing card. Each recent recording SHALL show title, artist, date, and confirmation status. Unconfirmed recordings SHALL have confirm (checkmark) and discard (xmark) action buttons. Tapping a recording SHALL select it for the Inspector panel.

#### Scenario: Recent recordings are displayed
- **WHEN** there are 3 pending recordings in the library's Pending folder
- **THEN** the Recent Recordings section SHALL list all 3 recordings with title, artist (if available), and date

#### Scenario: User confirms a recording
- **WHEN** the user taps the checkmark button on an unconfirmed recording
- **THEN** the recording SHALL be moved from Pending to the album directory and marked as complete

#### Scenario: User discards a recording
- **WHEN** the user taps the xmark button on an unconfirmed recording
- **THEN** the recording file SHALL be deleted and the entry removed from the list

#### Scenario: User selects a recording for Inspector
- **WHEN** the user taps on a recording row in the Recent Recordings section
- **THEN** the Inspector panel SHALL display that recording's metadata

### Requirement: Recent Recordings empty state
When there are no recent recordings, the section SHALL display a `ContentUnavailableView` or equivalent empty state with an appropriate SF Symbol and descriptive text.

#### Scenario: No recent recordings
- **WHEN** the Pending folder is empty and there are no recent recordings
- **THEN** the section SHALL display an empty state with text "No Recent Recordings" and subtitle "Captured audio will appear here."

### Requirement: Recent Recordings section shows a Clear All button when non-empty
The Recent Recordings section header SHALL display a "Clear All" button when at least one recent recording is present. When the list is empty, the button SHALL NOT be displayed.

#### Scenario: Clear All button is hidden when the list is empty
- **WHEN** the Recent Recordings list is empty
- **THEN** the "Clear All" button SHALL NOT be visible in the section header

#### Scenario: Clear All button is visible when the list has items
- **WHEN** the Recent Recordings list contains one or more recordings
- **THEN** the "Clear All" button SHALL be visible in the section header alongside the count badge

### Requirement: Tapping Clear All requires confirmation before discarding
Tapping the "Clear All" button SHALL present a confirmation alert. The alert SHALL offer a destructive "Clear All" option and a "Cancel" option. Only the destructive option SHALL discard recordings; cancel SHALL leave the list unchanged.

#### Scenario: User cancels the confirmation
- **WHEN** the user taps the "Clear All" button and then taps "Cancel" in the confirmation alert
- **THEN** no recordings SHALL be discarded and the Recent Recordings list SHALL remain unchanged

#### Scenario: User confirms the clear
- **WHEN** the user taps the "Clear All" button and then taps the destructive "Clear All" option in the confirmation alert
- **THEN** the system SHALL discard every recording currently shown in the Recent Recordings list using the same per-item discard behavior as the row-level xmark action, and the list SHALL become empty
