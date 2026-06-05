## 1. Refactor ToolbarControls

- [x] 1.1 Remove all explicit `.buttonStyle(...)` from toolbar controls — macOS defaults apply
- [x] 1.2 Change Start button label from "Start Monitoring" to "Monitor"
- [x] 1.3 Remove the destructive button role from Stop button, replace with `.tint(.red)`
- [x] 1.4 Delete `recordingIndicator` computed property and all its usage
- [x] 1.5 Remove `indicatorVisible` @State property and related `.onAppear`
- [x] 1.6 Remove the `HStack` wrapper and `ToolbarControls` struct — replaced with extracted subview structs

## 2. Decompose toolbar items in ContentView

- [x] 2.1 Replace the single `ToolbarItem(placement: .primaryAction) { ToolbarControls(...) }` with three separate `ToolbarItem`s
- [x] 2.2 Place Monitor/Stop button in `ToolbarItem(placement: .primaryAction)`
- [x] 2.3 Place Library picker in `ToolbarItem(placement: .automatic)`
- [x] 2.4 Place Open Library Folder button in `ToolbarItem(placement: .automatic)`
- [x] 2.5 When no library exists, show only the Create Library button in `.primaryAction` placement

## 3. Clean up ToolbarControls

- [x] 3.1 `setupButton` replaced by `CreateLibraryButton` struct, used from ContentView
- [x] 3.2 Remove all explicit `.controlSize(.small)` overrides — macOS toolbar defaults apply
- [x] 3.3 No more HStack-level animations
- [x] 3.4 ToolbarControls.swift kept as home for the four extracted view structs

## 4. Verify

- [x] 4.1 Build — compiles cleanly
- [ ] 4.2 Test: No library → "Create Library" button shown, Monitor button hidden
- [ ] 4.3 Test: Library exists → Monitor button shown, library picker and folder button visible
- [ ] 4.4 Test: Click Monitor → button changes to "Stop" (red tint)
- [ ] 4.5 Test: Click Stop → button returns to "Monitor", monitoring stops
- [ ] 4.6 Test: Recording a track → `MonitoringBannerView` shows recording indicator, toolbar has no duplicate indicator
