## Context

iHeard is a macOS app that captures system audio and saves lossless ALAC recordings. Completed tracks land in `<library>/Pending/` as `.m4a` files. The "Recent Recordings" UI list currently works by:

1. Scanning `Pending/` once at app launch (`syncPendingRecordings()`)
2. Imperatively inserting/removing items from an in-memory `[RecentRecording]` array when the user confirms, discards, or when a new recording finishes

There is **no file system monitoring**. If a file appears in `Pending/` outside the normal flow (crash recovery, external tool), the UI never sees it. If a file is deleted externally, the list shows a stale entry.

The goal is to make the UI list a live mirror of the `Pending/` directory contents.

## Goals / Non-Goals

**Goals:**
- The `RecentRecordings` list is derived from file system state, not in-memory mutation
- New files appearing in `Pending/` (from any source) appear in the UI within seconds
- Files removed from `Pending/` (by confirm, discard, or external deletion) disappear from the UI automatically
- SwiftData `Recording` records are upserted in response to file system events
- The existing confirm/discard/edit flows continue to work

**Non-Goals:**
- Monitoring album folders (only `Pending/` matters for this change)
- Supporting multiple simultaneous libraries being watched (only the active library's `Pending/` is watched)
- Real-time waveform or playback features
- Changing the `Recording` SwiftData model schema

## Decisions

### 1. File watching mechanism: `FSEventStream`

**Choice**: Use Apple's `FSEventStream` API via `FSEventStreamCreate` to monitor the `Pending/` directory.

**Why over DispatchSource**: `DispatchSource.makeFileSystemObjectSource` monitors a file descriptor and only tells you the *type* of event (write/delete/rename) on the directory — it does NOT tell you *which file* changed. This forces a full directory rescan on every event. Worse, if the directory is deleted and recreated (different inode), the fd becomes stale and monitoring silently breaks. In sandboxed apps, `DispatchSource` behavior with directory fds is unreliable and poorly documented.

**Why over `NSFilePresenter`**: `NSFilePresenter` is coordination-focused (file conflict resolution), not event-focused. It's heavier and doesn't give us the raw file add/remove/change events we need.

**Why FSEventStream**: Provides the specific file paths that changed, with rich event flags (`Created`, `Removed`, `Renamed`, `Modified`). Built-in latency parameter handles event coalescing automatically. Resilient to directory deletion/recreation. The de facto standard for macOS file monitoring — used by Apple's own Directory Monitor, Chokidar, watchdog, fswatch, and virtually every real-world macOS file watcher.

**Implementation**: Create an `FSEventStream` watching the `Pending/` directory path with `kFSEventStreamCreateFlagFileEvents` for file-level granularity. Set a latency of ~0.1s for event coalescing. The callback receives changed file paths and event flags — use these to update the published state directly, without a full directory rescan.

### 2. Architecture: Dedicated `PendingFolderWatcher` service

**Choice**: Extract file watching into a standalone `PendingFolderWatcher` class that:
- Owns the `FSEventStream` lifecycle
- Publishes a `[PendingFileState]` array via `@Published`
- Processes file paths and event flags from the FSEventStream callback
- Manages security-scoped resource access

**Why**: Separates concerns. `RecordingViewModel` becomes a consumer of file system state rather than the producer. This makes the system testable (mock the watcher) and keeps the ViewModel from becoming a God object.

### 3. Reconciliation strategy: Event-driven path updates

**Choice**: Use the file paths and event flags from `FSEventStream` callbacks to directly add, remove, or update entries in the published state array. Fall back to a full directory scan only on initial startup or if `kFSEventStreamEventFlagMustScanSubDirs` is set.

**Why**: `FSEventStream` with `kFSEventStreamCreateFlagFileEvents` tells us exactly which file changed and how. We can maintain the state array incrementally — no need to rescan the entire directory on each event. A full scan is only needed at startup to establish the initial state.

### 4. SwiftData upsert pattern

**Choice**: When a new file appears, check if a `Recording` record with that `filePath` already exists. If yes, update it. If no, create one. When a file disappears, mark the record as `isComplete = true` (if it was moved via confirm) or delete it (if discarded/deleted externally).

**Why**: Handles the case where `saveRecording()` already created a record for a file the watcher then discovers. Avoids duplicates.

### 5. Sorting: by file creation date (newest first)

**Choice**: The list is sorted by file creation date, descending. This matches the current behavior (`startedAt` which is set to creation date) and is naturally available from file system metadata.

### 6. Lifecycle: Watcher starts/stops with library selection

**Choice**: The watcher is started when a library is selected and stopped when the library changes or the app deallocates. The watcher does NOT persist across library switches — only the active library's `Pending/` is watched.

## Risks / Trade-offs

- **[Risk] FSEventStream lifecycle**: If the stream is not properly stopped and released, resources leak. → Mitigation: Call `FSEventStreamStop` + `FSEventStreamInvalidate` + `FSEventStreamRelease` in `stopWatching()` and `deinit`. Use a `defer` pattern.

- **[Risk] Event dropped flags**: `FSEventStream` can set `kFSEventStreamEventFlagKernelDropped` or `kFSEventStreamEventFlagUserDropped` if events backlog. → Mitigation: When these flags are detected, fall back to a full directory scan to reconcile state.

- **[Risk] Security-scoped resource access**: The `Pending/` directory is accessed via security-scoped bookmarks. The `FSEventStream` must be created within the security-scoped context. → Mitigation: Ensure `startAccessingSecurityScopedResource()` is called before creating the stream, and `stopAccessing...` after stopping it.

- **[Trade-off] Memory**: Each scan creates a small array of file URLs. For typical Pending folder sizes (<50 files), this is negligible. For abnormally large Pending folders, we could add a cap, but this is unlikely in practice.

- **[Trade-off] External deletion handling**: If a user deletes a `.m4a` file from `Pending/` via Finder, the watcher detects it and removes the UI entry. The corresponding SwiftData record is deleted. This is the desired behavior but could be surprising if the user expected the record to persist as a "ghost" entry.
