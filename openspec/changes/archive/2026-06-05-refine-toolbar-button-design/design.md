## Context

The current toolbar implementation packs all controls into a single `ToolbarItem(placement: .primaryAction)` wrapping an `HStack` in `ToolbarControls.swift`. The monitoring button uses `.borderedProminent` — a filled-button style that violates macOS toolbar conventions. The compact recording indicator duplicates information shown in `MonitoringBannerView`. The spec calls for `.unifiedCompact` toolbar style, which was never implemented and is now deemed unnecessary.

## Goals / Non-Goals

**Goals:**
- Make the toolbar look and feel like a native macOS app toolbar
- Remove all explicit `.buttonStyle(...)` overrides — let macOS toolbar defaults apply
- Remove all explicit `.controlSize(.small)` — let macOS toolbar default sizing apply
- Decompose the single monolithic `ToolbarItem` into three independent items with natural spacing
- Remove the recording indicator from toolbar — `MonitoringBannerView` is the sole source of recording state
- Remove `.unifiedCompact` from the spec

**Non-Goals:**
- Changing the monitoring button's icon (keeps `record.circle` / `stop.circle.fill`)
- Changing library picker or open-folder button behavior
- Modifying `MonitoringBannerView`
- Adding new toolbar controls

## Decisions

### 1. Button style: macOS defaults

**Decision**: Remove all explicit `.buttonStyle(...)` modifiers from toolbar controls. macOS automatically applies the appropriate style to buttons in a toolbar context — `.bordered` for labeled buttons, `.plain` for icon-only buttons. The Stop state uses `.tint(.red)` to visually distinguish it from the Start state without overriding the button style.

```swift
// Start state
Button {
    monitoringVM.startMonitoring()
} label: {
    Label("Monitor", systemImage: "record.circle")
}
.disabled(!libraryVM.isSetupComplete)

// Stop state
Button {
    monitoringVM.stopRecording()
} label: {
    Label("Stop", systemImage: "stop.circle.fill")
}
.tint(.red)
```

**Rationale**: macOS 14+ automatically gives toolbar buttons a native appearance (`.bordered` for labeled buttons, `.plain` for icon buttons). Removing explicit overrides ensures the toolbar always looks native regardless of OS version, and avoids fighting the system. The `.tint(.red)` on the Stop state communicates "stop" through color without an aggressive `.destructive` fill.

**Alternatives considered**:
- Keep `.borderedProminent` — rejected, looks like an iOS CTA, not a macOS toolbar button
- Use explicit `.bordered` — rejected, macOS defaults already provide this for toolbar buttons; explicit style is redundant
- `.destructive` role — rejected, applies filled red background with `.borderedProminent`

### 2. Control size: macOS defaults

**Decision**: Remove all explicit `.controlSize(.small)` modifiers. macOS toolbar controls automatically use the appropriate size for the toolbar context.

**Rationale**: Overriding control size to `.small` in a toolbar is unnecessary — macOS already sizes toolbar items appropriately. Removing the override ensures the Items are correctly sized across macOS versions.

### 3. Toolbar item decomposition

**Decision**: Restructure `ContentView.swift` to host three `ToolbarItem`s directly instead of wrapping everything in a single `ToolbarControls` view.

```swift
// ContentView.swift
.toolbar {
    if libraryVM.isSetupComplete {
        ToolbarItem(placement: .primaryAction) {
            MonitoringToolbarButton(monitoringVM: monitoringVM, libraryVM: libraryVM)
        }
        ToolbarItem(placement: .automatic) {
            LibraryToolbarPicker(libraryVM: libraryVM)
        }
        ToolbarItem(placement: .automatic) {
            OpenLibraryFolderButton(libraryVM: libraryVM)
        }
    } else {
        ToolbarItem(placement: .primaryAction) {
            CreateLibraryButton(libraryVM: libraryVM)
        }
    }
}
```

`ToolbarControls.swift` is refactored into four standalone View structs: `MonitoringToolbarButton`, `LibraryToolbarPicker`, `OpenLibraryFolderButton`, `CreateLibraryButton`.

**primaryAction vs automatic placement:**
- `.primaryAction` places the primary control on the leading side
- `.automatic` places library/folder controls with automatic spacing between item groups
- This yields the visual appearance: `[Monitor]  |  [Library ▾] [📁]` with native toolbar spacing

**Rationale**: Three separate `ToolbarItem`s is the design pattern Apple expects. Each item is independent, gets natural spacing, and is individually customizable by the user.

**Alternatives considered**:
- Use `ToolbarItemGroup` — rejected, adds unnecessary nesting for independent items
- Keep `ToolbarControls` wrapper — rejected, it was the monolithic wrapper that caused the problem

### 4. Recording indicator removal

**Decision**: Delete `recordingIndicator` computed property from `ToolbarControls.swift`.

**Rationale**: `MonitoringBannerView` already displays recording state (red dot, elapsed time, filename, track title) in the content area. The toolbar indicator duplicates this information.

### 5. Button label: "Monitor" instead of "Start Monitoring"

**Decision**: Shorten the button label from "Start Monitoring" to "Monitor".

**Rationale**: Toolbar buttons should use concise labels. "Monitor" / "Stop" is clear and balanced.

## Risks / Trade-offs

- **[Risk] Removing explicit button styles may cause unexpected appearance on older macOS versions** → Mitigation: Target is macOS 14.2+, where toolbar button styling is stable and consistent.
- **[Risk] Removing recording indicator may make recording state harder to notice at a glance** → Mitigation: `MonitoringBannerView` appears at the top of the content area with a prominent red pulsing indicator.
- **[Trade-off] "Monitor" is slightly less descriptive than "Start Monitoring"** → Mitigation: `.help` tooltip retains the full description.
