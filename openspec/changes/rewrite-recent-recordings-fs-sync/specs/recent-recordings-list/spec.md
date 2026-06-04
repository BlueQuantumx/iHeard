## ADDED Requirements

### Requirement: Recent recordings list derived from file system
The `recentRecordings` list SHALL be derived from the `PendingFolderWatcher`'s published file state array, not from imperative in-memory mutation. Each entry in the list SHALL correspond to a `.m4a` file on disk in the `Pending/` directory.

#### Scenario: File appears → entry appears
- **WHEN** a new `.m4a` file is detected in `Pending/` by the watcher
- **THEN** a new entry appears in `recentRecordings` with metadata populated from the file (title from file name, creation date, file size)

#### Scenario: File disappears → entry disappears
- **WHEN** a `.m4a` file is removed from `Pending/` (by confirm, discard, or external deletion)
- **THEN** the corresponding entry is removed from `recentRecordings` automatically

#### Scenario: List sorted newest first
- **WHEN** the `Pending/` directory contains multiple files
- **THEN** `recentRecordings` is sorted by file creation date, most recent first

### Requirement: SwiftData upsert on file discovery
When a new file is detected, the system SHALL check if a `Recording` record with a matching `filePath` already exists. If it exists, the system SHALL update it. If not, the system SHALL create a new `Recording` record with `isComplete = false`.

#### Scenario: New file with no existing record
- **WHEN** a `.m4a` file appears in `Pending/` and no `Recording` record has a matching `filePath`
- **THEN** a new `Recording` record is inserted into SwiftData with `isComplete = false` and metadata extracted from the file

#### Scenario: New file with existing record
- **WHEN** a `.m4a` file appears in `Pending/` and a `Recording` record with the same `filePath` already exists
- **THEN** the existing record is updated (no duplicate created)

### Requirement: Confirm recording via file system
The `confirmRecording(id:)` action SHALL move the file from `Pending/` to the album subfolder using `MonitorSession.confirmTrack()`. The file removal from `Pending/` is detected by the watcher, which automatically removes the entry from `recentRecordings`.

#### Scenario: User confirms a recording
- **WHEN** the user clicks the confirm button on a `recentRecordings` entry
- **THEN** the system calls `MonitorSession.confirmTrack()` to move the file, and the watcher detects the file removal and updates the list

#### Scenario: Confirm fails
- **WHEN** `MonitorSession.confirmTrack()` returns nil (move failed)
- **THEN** the system shows an error message and the entry remains in `recentRecordings`

### Requirement: Discard recording via file system
The `discardRecording(id:)` action SHALL delete the file from `Pending/` using `FileManager`. The file removal is detected by the watcher, which automatically removes the entry from `recentRecordings`.

#### Scenario: User discards a recording
- **WHEN** the user clicks the discard button on a `recentRecordings` entry
- **THEN** the system deletes the file from disk, and the watcher detects the removal and updates the list

### Requirement: Edit metadata updates SwiftData
The `updateRecentRecording(id:title:artist:album:)` action SHALL update the corresponding `Recording` SwiftData record. The UI entry reflects the updated metadata from the published list.

#### Scenario: User edits recording metadata
- **WHEN** the user changes the title, artist, or album of a recording via the edit sheet
- **THEN** the SwiftData `Recording` record is updated and the `recentRecordings` entry reflects the new metadata
