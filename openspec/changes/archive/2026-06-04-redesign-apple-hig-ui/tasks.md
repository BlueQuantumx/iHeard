## 1. ViewModel Refactoring

- [x] 1.1 Create `MonitoringViewModel` with `@Published` properties: `isMonitoring`, `isRecordingTrack`, `currentTitle`, `currentArtist`, `currentAlbum`, `currentFileName`, `elapsedTime`, `displayInfo`, `displayElapsed` — extract monitoring/recording logic from `RecordingViewModel`
- [x] 1.2 Create `LibraryViewModel` with `@Published` properties: `libraries`, `currentLibrary`, `isSetupComplete` — extract library CRUD and selection logic from `RecordingViewModel`
- [x] 1.3 Create `RecordingStore` class to wrap SwiftData operations for recordings (confirm, discard, update metadata, reconcile pending files)
- [x] 1.4 Update `MonitorSession` to expose `@Published var isRecordingTrack: Bool` that updates when `trackState` transitions between `.waiting` and `.recording`
- [x] 1.5 Verify `RecordingViewModel` refactor compiles and all existing functionality works (monitoring start/stop, library management, recording confirm/discard)

## 2. Monitoring Status

- [x] 2.1 Add `isRecordingTrack` published property to `MonitorSession`, update in `transform()` state machine transitions
- [x] 2.2 Wire `MonitoringViewModel` to observe `MonitorSession.isRecordingTrack` and expose it to views
- [x] 2.3 Create monitoring status banner view for Home: green pulse + "Listening for music..." when monitoring-idle, red pulse + "Recording: [title]" + elapsed when recording-active
- [x] 2.4 Implement pulse animations: green (1.2s ease-in-out repeat) for monitoring, red (0.7s ease-in-out repeat) for recording

## 3. Toolbar Controls

- [x] 3.1 Create `ToolbarControls` view with three separate toolbar items: Start/Stop Monitoring button, Library picker, Open Library Folder button
- [x] 3.2 Implement Start/Stop Monitoring button: `record.circle` icon + "Start Monitoring" when idle, `stop.circle.fill` + "Stop" with destructive style when active; disabled with tooltip when no library
- [x] 3.3 Implement Library picker: `Picker` with `.menu` style, `books.vertical` icon, showing current library name; hidden when no libraries, replaced by "Create Library" button
- [x] 3.4 Implement Open Library Folder button: `folder` icon, reveals current library directory in Finder via `NSWorkspace.shared.selectFile`; disabled when no library active
- [x] 3.5 Implement compact recording indicator in toolbar: red pulsing dot + monospaced elapsed timer + truncated file name, visible only when `isRecordingTrack` is true
- [x] 3.6 Apply `.unifiedCompact` toolbar style to window, `.small` control size to all toolbar items, proper `ToolbarItem` placements

## 4. ContentView Three-Column Layout

- [x] 4.1 Refactor `ContentView` to three-column `NavigationSplitView`: sidebar (Home, Library) → content → inspector
- [x] 4.2 Remove Settings from sidebar `SidebarItem` enum; sidebar contains only Home and Library
- [x] 4.3 Add Inspector column with `.navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)`
- [x] 4.4 Add `@State var selectedRecording: Recording?` to ContentView for Inspector binding; wire selection from Library table and Recent Recordings
- [x] 4.5 Increase minimum window size to 900×560 in `iHeardApp.swift`
- [x] 4.6 Replace `RecordingViewModel` usage with `MonitoringViewModel` + `LibraryViewModel` in ContentView and child views

## 5. Now Playing View (Home)

- [x] 5.1 Rewrite `HomeView` with Apple HIG card layout: centered Now Playing card (max 480pt, `.regularMaterial`, 16pt corners) with artwork placeholder (120×120 gradient + music note), title, artist, album, progress bar, source app
- [x] 5.2 Implement empty state: `ContentUnavailableView` or custom VStack with `music.quarternote.3` icon, "No Music Playing" headline, descriptive subtitle
- [x] 5.3 Rewrite Recent Recordings section: each row shows title, artist, date, confirm/discard buttons for unconfirmed; tapping row selects for Inspector
- [x] 5.4 Implement Recent Recordings empty state with `ContentUnavailableView` and "No Recent Recordings" text
- [x] 5.5 Replace all Chinese strings in HomeView with English equivalents
- [x] 5.6 Remove `NowPlayingDisplay.swift` (replaced by integrated Now Playing card and monitoring banner)

## 6. Inspector Panel

- [x] 6.1 Create `InspectorView` with three sections: Metadata (editable TextField for Title, Artist, Album), Technical Info (read-only: Source App, Duration, File Size, Sample Rate, Channels, Bit Depth), File Actions (path display, Reveal in Finder, Copy Path)
- [x] 6.2 Implement Save/Cancel for metadata editing: Save updates SwiftData record and re-embeds metadata in .m4a file using `AVMutableMetadataItem`; Cancel reverts to original values
- [x] 6.3 Implement metadata re-embedding: read existing .m4a file, update AVMetadataItems for title/artist/album, write back using `AVAssetExportSession` or equivalent
- [x] 6.6 Handle error case: show alert "Cannot update metadata while the file is being written" when .m4a file is locked

## 7. Library Management View

- [x] 7.1 Rewrite `RecordingsList` with proper Table columns: Title (with music note icon), Artist, Album, Source App, Library, Duration, File Size
- [x] 7.2 Add selection binding to Table that updates `selectedRecording` for Inspector
- [x] 7.3 Implement Library filter picker in header: `Picker` with `.menu` style, "All Libraries" default, per-library filter options
- [x] 7.4 Implement context menu: "Reveal in Finder", "Copy File Path", separator, "Delete" (destructive)
- [x] 7.5 Implement keyboard shortcuts: Delete to delete selected, `⌘R` to reveal in Finder
- [x] 7.6 Implement header: "Recordings" title with `music.note.list` icon, filter picker, count label, sync button (`arrow.triangle.2.circlepath`)
- [x] 7.7 Implement empty state with `ContentUnavailableView`: `music.note.list` icon, "No Recordings Yet" title
- [x] 7.8 Replace all Chinese strings in RecordingsList with English

## 8. Settings Window

- [x] 8.1 Add `Settings` scene to `iHeardApp.swift` with `.windowStyle(.hiddenTitleBar)` or default settings style
- [x] 8.2 Create `SettingsView` as tabbed view with "Libraries" tab (`books.vertical` icon) and "About" tab (`info.circle` icon)
- [x] 8.3 Implement Libraries tab: list of libraries with select/change-directory/delete actions, "+" button to create new library with name sheet + `NSOpenPanel`
- [x] 8.4 Implement About tab: app name, version, file format description, audio technical details
- [x] 8.5 Remove Settings from sidebar navigation; ensure `⌘,` opens Settings window

## 9. String Unification & Polish

- [x] 9.1 Audit and replace all remaining Chinese strings across all views with English (SettingsView, RecordingControls, HomeView, RecordingsList)
- [x] 9.2 Add proper accessibility labels and help tooltips to all interactive controls
- [x] 9.3 Add `.animation` modifiers for state transitions (monitoring start/stop, recording indicator appearance/disappearance)
- [x] 9.4 Verify all error alerts use English messages

## 10. Verification

- [x] 10.1 Build the project and fix all compilation errors
- [x] 10.2 Test monitoring start/stop flow: verify toolbar states, banner appearance, and audio capture
- [x] 10.3 Test recording flow: start monitoring → play music → verify track detection → verify recording indicator → verify file saved to Pending
- [x] 10.4 Test Inspector: select recording in Library table → verify metadata display → edit metadata → save → verify .m4a metadata updated
- [x] 10.5 Test Library management: create library, switch library, change directory, delete library
- [x] 10.6 Test Settings window: open via ⌘,, verify Libraries and About tabs, create library from Settings
- [x] 10.7 Test keyboard shortcuts: ⌘R reveal in Finder, Delete to delete, ⌘, for Settings
- [x] 10.8 Verify minimum window size (900×560) and three-column layout at various sizes
