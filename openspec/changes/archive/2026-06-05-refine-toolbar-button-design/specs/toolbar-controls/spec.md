## MODIFIED Requirements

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

### Requirement: Toolbar follows native macOS style
The toolbar SHALL use three independent `ToolbarItem`s: the Monitor/Stop button with `.primaryAction` placement, the Library picker with `.automatic` placement, and the Open Library Folder button with `.automatic` placement. No explicit `.buttonStyle` or `.controlSize` overrides SHALL be applied — macOS defaults SHALL determine toolbar button appearance.

#### Scenario: Toolbar renders with native spacing
- **WHEN** the main window is displayed
- **THEN** the toolbar SHALL show three controls in a single row with native macOS toolbar spacing between item groups

#### Scenario: Library controls are separated from action controls
- **WHEN** the library picker and open-folder button are displayed
- **THEN** they SHALL appear in a visually distinct group from the Monitor/Stop button

## REMOVED Requirements

### Requirement: Compact recording indicator in toolbar
**Reason**: Recording state information (red dot, elapsed time, filename) is displayed in `MonitoringBannerView` within the content area. The toolbar indicator duplicates this information, creating redundancy without adding value.
**Migration**: Recording state is visible exclusively in `MonitoringBannerView` at the top of the content area.

### Requirement: Toolbar follows unified compact style
**Reason**: `.unifiedCompact` toolbar style was specified in an earlier redesign but never implemented. The native toolbar style provides adequate appearance for this app's needs.
**Migration**: No migration needed — `.unifiedCompact` was never applied to the toolbar.
