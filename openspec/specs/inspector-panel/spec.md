## Purpose

The Inspector Panel is the third column of the NavigationSplitView, displaying and allowing editing of recording metadata with sections for Metadata (editable), Technical Info (read-only), and File Actions.

## Requirements

### Requirement: Inspector panel displays recording metadata
The Inspector panel (third column of `NavigationSplitView`) SHALL display metadata for the currently selected recording. It SHALL have three sections: Metadata (editable), Technical Info (read-only), and File Actions.

#### Scenario: Recording is selected
- **WHEN** a recording with title "Bohemian Rhapsody", artist "Queen", album "A Night at the Opera", source "Music", duration 354s, file size 42MB, sample rate 44100Hz, 2 channels, 16-bit is selected
- **THEN** the Inspector SHALL display all metadata fields organized into Metadata, Technical Info, and File Actions sections

#### Scenario: No recording is selected
- **WHEN** no recording is selected in the content area
- **THEN** the Inspector SHALL display a placeholder with SF Symbol `doc.text.magnifyingglass` and text "Select a recording to view details"

### Requirement: Metadata section is editable
The Metadata section SHALL contain editable `TextField`s for Title, Artist, and Album. Changes SHALL be saved to SwiftData and re-embedded into the .m4a file's metadata when the user clicks Save or presses Return.

#### Scenario: User edits and saves metadata
- **WHEN** the user changes the Title field from "Bohemian Rhapsody" to "Bohemian Rhapsody (Remastered)" and clicks Save
- **THEN** the SwiftData record SHALL be updated, the .m4a file's embedded metadata SHALL be updated, and the Inspector SHALL reflect the new value

#### Scenario: User cancels editing
- **WHEN** the user modifies a field and clicks Cancel (or presses Escape)
- **THEN** all fields SHALL revert to their original values and no changes SHALL be persisted

#### Scenario: Save fails due to file in use
- **WHEN** the user tries to save metadata but the .m4a file is currently being written to by the encoder
- **THEN** an error alert SHALL be displayed: "Cannot update metadata while the file is being written."

### Requirement: Technical Info section is read-only
The Technical Info section SHALL display: Source App, Duration (formatted as M:SS), File Size (formatted with ByteCountFormatter), Sample Rate (e.g., "44,100 Hz"), Channels (e.g., "Stereo"), and Bit Depth. These fields SHALL NOT be editable.

#### Scenario: Technical info displays correctly
- **WHEN** a recording has duration 354s, file size 42000000 bytes, sample rate 44100, 2 channels, 16-bit depth
- **THEN** the Inspector SHALL display "5:54" for duration, "~42 MB" for file size, "44,100 Hz" for sample rate, "Stereo" for channels, and "16-bit" for bit depth

### Requirement: File Actions section provides file operations
The File Actions section SHALL display the file path (truncated with middle truncation) and provide two buttons: "Reveal in Finder" (opens Finder with the file selected) and "Copy Path" (copies the file path to clipboard).

#### Scenario: Reveal in Finder
- **WHEN** the user clicks "Reveal in Finder"
- **THEN** Finder SHALL open and highlight the recording file using `NSWorkspace.shared.selectFile`

#### Scenario: Copy path
- **WHEN** the user clicks "Copy Path"
- **THEN** the file's full path SHALL be copied to the system clipboard and a brief confirmation SHALL be shown

### Requirement: Inspector column width and visibility
The Inspector column SHALL have a minimum width of 260pt, ideal width of 300pt, and maximum width of 380pt. It SHALL be collapsible via the standard `NavigationSplitView` column toggle.

#### Scenario: Inspector renders at ideal width
- **WHEN** the main window is at default size
- **THEN** the Inspector column SHALL be approximately 300pt wide

#### Scenario: Inspector is collapsed
- **WHEN** the user collapses the Inspector column
- **THEN** the content area SHALL expand to fill the available space and the Inspector toggle button SHALL remain accessible
