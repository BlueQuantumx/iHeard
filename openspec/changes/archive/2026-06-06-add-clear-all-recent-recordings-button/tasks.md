## 1. Store: bulk-clear helper

- [x] 1.1 Add `clearAllRecentRecordings()` to `iHeard/ViewModels/RecordingStore.swift` that snapshots the current `recentRecordings` IDs and calls `discardRecording(id:)` for each.
- [x] 1.2 Add a logger line confirming the bulk clear started and how many items were removed.

## 2. View: header button and confirmation dialog

- [x] 2.1 In `iHeard/Views/HomeView.swift`, add `@State private var showClearAllConfirm = false` to `HomeView`.
- [x] 2.2 In `recentRecordingsSection`, add a "Clear All" button next to the count badge that is visible only when `!recordingStore.recentRecordings.isEmpty`, and sets `showClearAllConfirm = true` on tap.
- [x] 2.3 Attach a `.confirmationDialog` to `recentRecordingsSection` with a destructive "Clear All" action (calls `recordingStore.clearAllRecentRecordings()` and clears `selectedRecording` if its `persistentID` is no longer fetchable) and a "Cancel" action that does nothing.
- [x] 2.4 If `selectedRecording` is non-nil after the bulk clear, fetch the recording by ID via `recordingStore.fetchRecording(id:)`; if it returns `nil`, set `selectedRecording = nil`.

## 3. Verification

- [x] 3.1 Build the `iHeard` scheme in Xcode and confirm there are no new warnings or errors in the changed files.
- [x] 3.2 Launch the app, populate at least two recordings into the Pending folder, and confirm:
  - "Clear All" button is hidden when the list is empty.
  - "Clear All" button is visible when the list has items.
  - Tapping the button shows the destructive confirmation dialog.
  - Cancel leaves the list unchanged.
  - Confirm empties the list, deletes the audio files, and removes the SwiftData rows.
  - If a deleted recording was selected, the Inspector panel no longer shows stale metadata.
