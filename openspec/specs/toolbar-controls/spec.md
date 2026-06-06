## Purpose

The Toolbar Controls provide three distinct, clearly separated controls: Start/Stop Monitoring button, Library picker, and Open Library Folder button. Recording state is displayed in the content area via MonitoringBannerView.

## Requirements

### Requirement: Start/Stop Monitoring button in toolbar
The toolbar SHALL contain a dedicated Start/Stop Monitoring button. When monitoring is inactive, it SHALL display with SF Symbol `record.circle` and label "Monitor". When monitoring is active, it SHALL display with SF Symbol `stop.circle.fill` (tinted red) and label "Stop". The button SHALL rely on macOS default toolbar styling (no explicit `.buttonStyle` override). The Stop state SHALL use `.tint(.red)` instead of a `.destructive` role.

#### Scenario: Start monitoring
- **WHEN** monitoring is not active and the user clicks the Monitor button
- **THEN** the audio capture engine SHALL start, the button SHALL change to "Stop" with red-tinted icon, and the monitoring status indicators SHALL appear

#### Scenario: Stop monitoring
- **WHEN** monitoring is active and the user clicks the Stop button
- **THEN** the audio capture engine SHALL stop, all recording state SHALL reset, and the button SHALL return to "Monitor"

#### Scenario: No library configured
- **WHEN** no library is set up and the user sees the toolbar
- **THEN** the Monitor button SHALL be disabled and show a tooltip "Create a library first"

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

### Requirement: Toolbar follows native macOS style
The toolbar SHALL use three independent `ToolbarItem`s: the Monitor/Stop button with `.primaryAction` placement, the Library picker with `.automatic` placement, and the Open Library Folder button with `.automatic` placement. No explicit `.buttonStyle` or `.controlSize` overrides SHALL be applied — macOS defaults SHALL determine toolbar button appearance.

#### Scenario: Toolbar renders with native spacing
- **WHEN** the main window is displayed
- **THEN** the toolbar SHALL show three controls in a single row with native macOS toolbar spacing between item groups

#### Scenario: Library controls are separated from action controls
- **WHEN** the library picker and open-folder button are displayed
- **THEN** they SHALL appear in a visually distinct group from the Monitor/Stop button
