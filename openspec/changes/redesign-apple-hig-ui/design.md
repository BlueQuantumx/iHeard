## Context

iHeard is a macOS-only (14.2+) SwiftUI app that captures system audio and automatically records individual songs as ALAC `.m4a` files. The current UI uses a two-column `NavigationSplitView` with a sidebar (Home, Library, Settings) and a detail area. The toolbar contains a single monolithic `RecordingControls` view that conflates library selection, recording start/stop, and status display. There is no Inspector panel for metadata editing. The `RecordingViewModel` is a 419-line monolithic `ObservableObject` that handles all state. UI strings are a mix of Chinese and English.

Key constraints:
- macOS 14.2+ (Sonoma) — can use `ContentUnavailableView`, three-column `NavigationSplitView`, `@Observable` macro
- SwiftData for persistence — `Recording` and `MusicLibrary` are `@Model` classes
- No third-party dependencies — all stock SwiftUI/AppKit/SwiftData
- Sandboxed app with audio capture and user-selected file access entitlements
- `MonitorSession` has an internal `TrackState` enum (`.waiting` / `.recording`) that is not exposed to the UI layer

## Goals / Non-Goals

**Goals:**
- Deliver a polished macOS app UI that follows Apple Human Interface Guidelines
- Clearly distinguish monitoring state (audio capture running, waiting for tracks) from recording state (actively capturing a specific track)
- Provide a three-column layout with Inspector for metadata viewing/editing
- Redesign toolbar with three distinct, well-labeled controls
- Move Settings to a dedicated macOS Settings window
- Unify all UI strings to English
- Maintain all existing functionality — no feature regression

**Non-Goals:**
- iOS/iPadOS support
- Audio playback within the app
- Artwork fetching or embedding from online sources
- Cloud sync or sharing features
- Full localization/i18n infrastructure (only English for now, but structure for future)
- Changing the audio capture or encoding pipeline

## Decisions

### 1. Three-column NavigationSplitView layout

**Decision**: Use `NavigationSplitView` with three columns: sidebar → content → inspector.

**Rationale**: This is the standard macOS pattern for apps with a collection + detail view (Mail, Notes, Music). The Inspector shows metadata for a selected recording without requiring a modal sheet. The current two-column layout has no room for metadata inspection.

**Alternatives considered**:
- Modal sheet for metadata editing (current approach) — rejected because it interrupts workflow and doesn't allow browsing recordings while viewing metadata
- Separate window for Inspector — rejected as overly complex for a single-window app

### 2. ViewModel refactoring strategy

**Decision**: Split `RecordingViewModel` into two focused ViewModels:
- `MonitoringViewModel`: monitoring/recording state, now-playing display, elapsed timer
- `LibraryViewModel`: library CRUD, library selection, current library

Keep a thin coordinator in `ContentView` that owns both and passes them to child views.

**Rationale**: The current monolithic ViewModel violates single responsibility. Splitting reduces cognitive load and makes each ViewModel testable in isolation. The `Recording`-related operations (confirm, discard, metadata update) stay with a `RecordingStore` that wraps SwiftData operations.

**Alternatives considered**:
- `@Observable` macro (iOS 17+) — rejected for now because the existing codebase uses `ObservableObject`/`@Published` consistently; migrating would be a larger change with no functional benefit
- Keep single ViewModel — rejected due to 419-line size and growing complexity

### 3. Monitoring vs. Recording state model

**Decision**: Expose two distinct boolean states from `MonitorSession` to the UI:
- `isMonitoring: Bool` — audio capture engine is running (set in `startMonitoring`/`stopRecording`)
- `isRecordingTrack: Bool` — a fresh track was detected and encoder is actively writing (derived from `trackState == .recording`)

Add a `@Published var isRecordingTrack` to `MonitorSession` that updates in the `transform` state machine.

**Rationale**: The current UI only has `isRecording` which maps to `isMonitoring`. Users cannot tell if the app is just listening or actively recording a song. These are fundamentally different states that need distinct visual treatment.

**Alternatives considered**:
- Enum state (`idle`, `monitoring`, `recording`) — rejected because `isMonitoring` and `isRecordingTrack` are orthogonal in edge cases (e.g., monitoring but between tracks)

### 4. Toolbar design

**Decision**: Replace `RecordingControls` with three separate `ToolbarItem`s:
1. **Start/Stop Monitoring** — `Button` with SF Symbol `antenna.radiowaves.left.and.right` (monitoring) / `stop.circle.fill` (stop). Toggles `isMonitoring`.
2. **Library Picker** — `Picker` with `.menu` style, SF Symbol `books.vertical`. Shows current library name.
3. **Open Library Folder** — `Button` with SF Symbol `folder`. Reveals current library directory in Finder via `NSWorkspace`.

When actively recording a track, show a compact recording indicator (red dot + elapsed time) as a fourth toolbar item.

**Rationale**: Separate controls follow the HIG principle of clear, single-purpose controls. The current monolithic `RecordingControls` view tries to show too much in one toolbar item.

### 5. Inspector panel design

**Decision**: Inspector is the third column of `NavigationSplitView`, shown when a `Recording` is selected. It has three sections:
- **Metadata** (editable): Title, Artist, Album — `TextField`s with a Save button that updates SwiftData and re-embeds metadata in the .m4a file
- **Technical Info** (read-only): Source App, Duration, File Size, Sample Rate, Channels, Bit Depth
- **File** (actions): File path display, "Reveal in Finder" button, "Copy Path" button

When no recording is selected, Inspector shows a placeholder: "Select a recording to view details."

**Rationale**: This follows the macOS Inspector pattern (Xcode, Mail, Finder). Inline editing is more efficient than modal sheets for metadata correction.

### 6. Settings as separate window

**Decision**: Add a `Settings` scene to `iHeardApp.swift` with two tabs:
- **Libraries**: Library management (create, select, change directory, delete)
- **About**: File format info, version, links

Remove Settings from the sidebar. Access via standard `⌘,` keyboard shortcut or app menu.

**Rationale**: macOS HIG recommends Settings as a separate window, not a sidebar item. This also frees up sidebar space for the primary content areas.

### 7. UI string unification

**Decision**: Replace all Chinese strings with English. Do not add `Localizable.strings` yet — use string literals directly.

**Rationale**: The current mix of Chinese and English is inconsistent. Full English provides a clean baseline. Localization infrastructure can be added later when needed.

## Risks / Trade-offs

- **[Risk] Large UI rewrite may introduce regressions** → Mitigation: Keep all service-layer code (`AudioCaptureEngine`, `AudioEncoder`, `MonitorSession`, `NowPlayingMonitor`, `PendingFolderWatcher`) unchanged. Only modify View and ViewModel layers. Test recording workflow end-to-end after each task.

- **[Risk] Inspector metadata re-embedding requires reading and rewriting .m4a files** → Mitigation: Use `AVAssetExportSession` or `AVMutableMetadataItem` to update metadata in-place. This is a well-supported AVFoundation operation. Add error handling for files that are currently being written to.

- **[Risk] Three-column NavigationSplitView may feel cramped at minimum window size (720×500)** → Mitigation: Increase minimum window size to 900×560. Inspector column can be collapsed when not needed. Use `.navigationSplitViewColumnWidth` to set sensible min/ideal/max widths.

- **[Trade-off] Not migrating to @Observable macro** → Keeps consistency with existing codebase but misses out on performance benefits. Acceptable for now; can be done as a follow-up.

- **[Trade-off] No localization infrastructure** → Faster to implement but will require refactoring if i18n is needed. Acceptable since the app is currently single-language.
