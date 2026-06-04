## Purpose

The Library Management View displays all confirmed recordings in a SwiftUI Table with filtering, selection-driven Inspector binding, context menus, and keyboard shortcuts following macOS table conventions.

## Requirements

### Requirement: Library view displays recordings in a Table
The Library view SHALL display all confirmed (complete) recordings in a SwiftUI `Table` with columns: Title (with music note icon), Artist, Album, Source App, Library, Duration, and File Size. The table SHALL support alternating row backgrounds and inset style.

#### Scenario: Recordings are displayed in table
- **WHEN** there are 5 confirmed recordings across 2 libraries
- **THEN** the table SHALL display all 5 recordings with proper column formatting

#### Scenario: Table is empty
- **WHEN** there are no confirmed recordings
- **THEN** a `ContentUnavailableView` SHALL display with SF Symbol `music.note.list`, title "No Recordings Yet", and subtitle "Captured audio will appear here."

### Requirement: Library filter picker
The Library view header SHALL contain a Library filter `Picker` (`.menu` style) that allows filtering recordings by library. The default selection SHALL be "All Libraries".

#### Scenario: Filter by specific library
- **WHEN** the user selects "Personal" from the library filter and there are 3 recordings in "Personal" and 2 in "Work"
- **THEN** the table SHALL display only the 3 recordings from "Personal"

#### Scenario: Show all libraries
- **WHEN** the user selects "All Libraries" from the filter
- **THEN** all recordings from all libraries SHALL be displayed

### Requirement: Recording selection drives Inspector
Selecting a recording in the Library table SHALL update the Inspector panel to display that recording's metadata. The selection SHALL support single selection only.

#### Scenario: User selects a recording
- **WHEN** the user clicks on a recording row in the table
- **THEN** the row SHALL be highlighted and the Inspector SHALL display that recording's metadata

#### Scenario: User deselects
- **WHEN** the user clicks on an empty area or presses Escape
- **THEN** the selection SHALL be cleared and the Inspector SHALL show the placeholder state

### Requirement: Context menu on recordings
Right-clicking a recording SHALL show a context menu with: "Reveal in Finder", "Copy File Path", separator, "Delete" (destructive). The Delete action SHALL remove the file from disk and the SwiftData record.

#### Scenario: Reveal in Finder from context menu
- **WHEN** the user right-clicks a recording and selects "Reveal in Finder"
- **THEN** Finder SHALL open with the file selected

#### Scenario: Delete from context menu
- **WHEN** the user right-clicks a recording and selects "Delete"
- **THEN** the file SHALL be removed from disk, the SwiftData record SHALL be deleted, and the table SHALL update

### Requirement: Keyboard shortcuts for recordings
The Library view SHALL support keyboard shortcuts: Delete/Backspace to delete selected recording, Return/Enter to select and show in Inspector, `⌘R` to reveal in Finder.

#### Scenario: Delete key deletes recording
- **WHEN** a recording is selected and the user presses Delete
- **THEN** the recording SHALL be deleted (same as context menu Delete)

#### Scenario: Command-R reveals in Finder
- **WHEN** a recording is selected and the user presses `⌘R`
- **THEN** Finder SHALL open with the file selected

### Requirement: Library view header with count and sync
The Library view header SHALL display the view title "Recordings" with SF Symbol `music.note.list`, the library filter picker, a recording count label, and a sync button (SF Symbol `arrow.triangle.2.circlepath`) that re-syncs the SwiftData records with files on disk.

#### Scenario: Sync button removes stale records
- **WHEN** the user clicks the sync button and 2 recordings have been deleted from disk externally
- **THEN** those 2 SwiftData records SHALL be removed and the table SHALL update
