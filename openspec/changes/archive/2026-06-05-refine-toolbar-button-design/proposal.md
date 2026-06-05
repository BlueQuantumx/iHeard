## Why

The toolbar's monitoring button uses `.borderedProminent` — an iOS-style filled button that looks out of place on macOS, where professional apps rely on macOS default toolbar styling. The compact recording indicator in the toolbar duplicates information already shown in `MonitoringBannerView`, creating visual clutter and information redundancy. Additionally, all toolbar controls are packed into a single `ToolbarItem`, bypassing native toolbar spacing and grouping.

## What Changes

- Remove all explicit `.buttonStyle(...)` modifiers from toolbar controls — let macOS toolbar defaults apply
- Remove all explicit `.controlSize(.small)` — let macOS toolbar default sizing apply
- Shorten button label from "Start Monitoring" to "Monitor"
- Split single `ToolbarItem(.primaryAction)` into three independent `ToolbarItem`s:
  - `.primaryAction` — Monitor/Stop button
  - `.automatic` — Library picker
  - `.automatic` — Open Library Folder button
- Remove the compact recording indicator (`recordingIndicator`) from the toolbar — recording state is displayed exclusively in `MonitoringBannerView`
- Remove the unimplemented `.unifiedCompact` toolbar style requirement from spec

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `toolbar-controls`: Remove button style overrides (let macOS defaults apply), update button label, toolbar item structure, remove recording indicator requirement, remove unified compact style requirement

## Impact

- `iHeard/Views/ToolbarControls.swift` — main implementation changes
- `iHeard/Views/ContentView.swift` — restructure `.toolbar` modifier to host multiple `ToolbarItem`s
- `openspec/specs/toolbar-controls/spec.md` — delta spec with updated requirements
