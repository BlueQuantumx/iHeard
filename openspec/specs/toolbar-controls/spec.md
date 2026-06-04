## Purpose

The Toolbar Controls provide three distinct, clearly separated controls: Start/Stop Monitoring button, Library picker, and Open Library Folder button, with a compact recording indicator during active capture.

## Requirements

### Requirement: Start/Stop Monitoring button in toolbar
The toolbar SHALL contain a dedicated Start/Stop Monitoring button. When monitoring is inactive, it SHALL display as a bordered prominent button with SF Symbol `record.circle` and label "Start Monitoring". When monitoring is active, it SHALL display as a bordered destructive button with SF Symbol `stop.circle.fill` and label "Stop".

#### Scenario: Start monitoring
- **WHEN** monitoring is not active and the user clicks the Start Monitoring button
- **THEN** the audio capture engine SHALL start, the button SHALL change to "Stop" with destructive styling, and the monitoring status indicators SHALL appear

#### Scenario: Stop monitoring
- **WHEN** monitoring is active and the user clicks the Stop button
- **THEN** the audio capture engine SHALL stop, all recording state SHALL reset, and the button SHALL return to "Start Monitoring"

#### Scenario: No library configured
- **WHEN** no library is set up and the user sees the toolbar
- **THEN** the Start Monitoring button SHALL be disabled and show a tooltip "Create a library first"

### Requirement: Library picker in toolbar
The toolbar SHALL contain a Library picker using `Picker` with `.menu` style. It SHALL display the current library name with SF Symbol `books.vertical`. Selecting a different library SHALL switch the active library.

#### Scenario: Library picker shows current library
- **WHEN** the app has 2 libraries ("Personal" and "Work") and "Personal" is active
- **THEN** the picker SHALL display "Personal" as the selected value with a `books.vertical` icon

#### Scenario: User switches library
- **WHEN** the user selects "Work" from the library picker
- **THEN** the active library SHALL change to "Work", the pending folder watcher SHALL update, and the UI SHALL reflect the new library

#### Scenario: No libraries exist
- **WHEN** no libraries have been created
- **THEN** the picker SHALL be hidden and a "Create Library" button SHALL be shown instead

### Requirement: Open Library Folder button in toolbar
The toolbar SHALL contain an "Open Library Folder" button with SF Symbol `folder`. Clicking it SHALL reveal the current library's directory in Finder using `NSWorkspace.shared.selectFile`.

#### Scenario: Open library folder
- **WHEN** the user clicks the Open Library Folder button and a library is active
- **THEN** Finder SHALL open and highlight the library directory

#### Scenario: No library active
- **WHEN** no library is active and the user sees the Open Library Folder button
- **THEN** the button SHALL be disabled

### Requirement: Compact recording indicator in toolbar
When a track is actively being recorded, the toolbar SHALL display a compact recording indicator showing: red pulsing dot, elapsed time (MM:SS monospaced), and current file name (truncated to 180pt max width). This indicator SHALL appear between the Start/Stop button and the Library picker.

#### Scenario: Recording indicator during active recording
- **WHEN** a track is being recorded with elapsed time 45s and file name "Queen - Bohemian Rhapsody.m4a"
- **THEN** the toolbar SHALL show a red pulsing `record.circle.fill`, "00:45" in monospaced font, and "Queen - Bohemian Rhapsody.m4a" truncated if needed

#### Scenario: Recording indicator hidden when not recording
- **WHEN** no track is being recorded (monitoring idle or monitoring off)
- **THEN** the compact recording indicator SHALL not be visible

### Requirement: Toolbar follows unified compact style
The window toolbar SHALL use `.unifiedCompact` style. All toolbar items SHALL use `.small` control size. Toolbar items SHALL be placed with `.primaryAction` placement for recording controls and `.automatic` for library/folder controls.

#### Scenario: Toolbar renders with unified compact style
- **WHEN** the main window is displayed
- **THEN** the toolbar SHALL use `.unifiedCompact` style with all controls visible in a single row
