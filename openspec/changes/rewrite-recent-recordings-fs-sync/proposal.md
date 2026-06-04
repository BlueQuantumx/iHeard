## Why

The current "Recent Recordings" list is driven by in-memory state and a one-time SwiftData scan at launch. If a `.m4a` file appears in `Pending/` while the app is running (e.g., after a crash recovery, or placed there by an external tool), the UI never reflects it until relaunch. Conversely, if a file is deleted outside the app, the list shows stale entries. The list needs to be a live mirror of what's actually on disk in each library's `Pending/` folder.

## What Changes

- Replace the current in-memory `recentRecordings` array + one-shot `syncPendingRecordings()` with a file-system-watching layer that monitors every library's `Pending/` directory in real time using `FSEventStream`.
- The UI list is derived entirely from the file system: a file appearing in `Pending/` = new entry; a file disappearing = entry removed.
- SwiftData `Recording` records are created/updated/deleted in response to file system events, not the other way around.
- Confirm/discard/edit actions continue to operate on the file system (move/delete files) and the UI updates automatically via the watcher.

## Capabilities

### New Capabilities
- `pending-folder-watcher`: Monitors `Pending/` directories across all libraries using `FSEventStream` (Apple's File System Events API). Receives specific file paths and event flags. Manages watcher lifecycle as libraries are added/removed.

### Modified Capabilities
- `recent-recordings-list`: The list is now derived from watcher events instead of in-memory mutation. The `RecentRecording` model and ViewModel responsibilities change significantly.

## Impact

- **Files to rewrite**: `RecordingViewModel.swift` (core rewrite), `HomeView.swift` (minor adjustments if model shape changes).
- **New code**: A `PendingFolderWatcher` service using `FSEventStream` (Apple's File System Events API) to monitor `Pending/` directories for real-time changes.
- **SwiftData model**: `Recording` model stays the same; usage pattern changes (event-driven upserts instead of imperative creates).
- **Dependencies**: No new external dependencies; `DispatchSource` / `FSEvents` are system frameworks.
- **Breaking**: The `recentRecordings` published property API changes from imperative array to event-driven snapshot. Any code that mutates `recentRecordings` directly must be updated.
