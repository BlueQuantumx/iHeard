## 1. PendingFolderWatcher Service

- [x] 1.1 Create `iHeard/Services/PendingFolderWatcher.swift` with a `@MainActor` class that has a `@Published var fileStates: [PendingFileState]` array
- [x] 1.2 Define the `PendingFileState` struct: `fileName: String`, `filePath: String`, `creationDate: Date`, `fileSize: Int64`
- [x] 1.3 Implement `startWatching(libraryDirectory: URL)` — ensure `Pending/` directory exists, create `FSEventStream` with `kFSEventStreamCreateFlagFileEvents` and latency ~0.1s
- [x] 1.4 Implement `stopWatching()` — call `FSEventStreamStop`, `FSEventStreamInvalidate`, `FSEventStreamRelease`, and `stopAccessingSecurityScopedResource()`
- [x] 1.5 Implement the `FSEventStreamCallback` — process file paths and event flags to add/remove/update entries in `fileStates`
- [x] 1.6 Implement initial directory scan for startup state establishment
- [x] 1.7 Handle `kFSEventStreamEventFlagMustScanSubDirs` by falling back to full directory scan
- [x] 1.8 Handle security-scoped resource access: `startAccessing` on start, `stopAccessing` on stop

## 2. SwiftData Upsert Integration

- [x] 2.1 In `RecordingViewModel`, add a method `upsertRecording(from fileState: PendingFileState)` that checks for existing `Recording` by `filePath` and creates or updates accordingly
- [x] 2.2 In `RecordingViewModel`, add a method `removeRecording(for filePath: String)` that deletes the SwiftData record when a file disappears from `Pending/`
- [x] 2.3 Wire the watcher's `fileStates` publisher to trigger upsert/remove for each changed entry

## 3. Rewrite RecordingViewModel

- [x] 3.1 Add `PendingFolderWatcher` as a property of `RecordingViewModel`
- [x] 3.2 Replace `syncPendingRecordings()` — on library selection, start the watcher instead of doing a one-shot scan
- [x] 3.3 Remove imperative `recentRecordings` mutations from `saveRecording()`, `confirmRecording()`, `discardRecording()`, and `updateRecentRecording()` — these now act on the file system and SwiftData only; the UI updates via the watcher
- [x] 3.4 Derive `recentRecordings` from the watcher's `fileStates` by mapping each `PendingFileState` to a `RecentRecording` (lookup SwiftData for metadata like artist/album/title)
- [x] 3.5 Update `selectLibrary()` to stop the old watcher and start a new one for the selected library
- [x] 3.6 Update `deleteLibrary()` to stop the watcher if the deleted library was active

## 4. Confirm/Discard Flow Updates

- [x] 4.1 Update `confirmRecording(id:)` to only call `MonitorSession.confirmTrack()` — the watcher detects the file removal and removes the entry automatically
- [x] 4.2 Update `discardRecording(id:)` to only delete the file from disk — the watcher detects the removal and removes the entry automatically
- [x] 4.3 Ensure error handling: if `confirmTrack()` fails, show error and the entry remains (file still on disk, watcher still sees it)

## 5. HomeView Adjustments

- [x] 5.1 Verify `HomeView` renders correctly with the new `recentRecordings` source (no changes expected if model shape stays the same)
- [x] 5.2 Test that the edit sheet still works with `RecentRecording` entries derived from file system state

## 6. Testing and Verification

- [x] 6.1 Manual test: launch app, verify `Pending/` files appear in the list
- [x] 6.2 Manual test: copy a `.m4a` file into `Pending/` while app is running — verify it appears in the list
- [x] 6.3 Manual test: confirm a recording — verify it disappears from the list
- [x] 6.4 Manual test: discard a recording — verify it disappears from the list
- [x] 6.5 Manual test: delete a file from `Pending/` via Finder — verify it disappears from the list
- [x] 6.6 Manual test: switch libraries — verify the watcher switches to the new library's `Pending/`
