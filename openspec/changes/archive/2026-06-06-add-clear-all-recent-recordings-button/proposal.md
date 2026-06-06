## Why

The Recent Recordings section on the Home view can accumulate many unconfirmed or completed entries during heavy recording sessions, and currently the only way to remove items is one-by-one via the discard button. Users need a fast way to clear the list in bulk without deleting individual rows.

## What Changes

- Add a "Clear All" button to the header of the Recent Recordings section on the Home view.
- The button SHALL only appear when the list is non-empty.
- Tapping the button SHALL show a confirmation alert before removing all recent recordings from the list and deleting their underlying files from disk.
- Tapping the cancel option in the alert SHALL dismiss it without changes.
- Tapping the confirm option SHALL iterate the current `recentRecordings` and discard each item using the existing per-item discard logic, then empty the list.

## Capabilities

### New Capabilities
- `recent-recordings-clear-all`: Bulk-clear capability for the Recent Recordings section, including header button placement, confirmation alert behavior, and bulk discard semantics.

### Modified Capabilities
- `now-playing-view`: The "Recent Recordings section on Home view" requirement gains a Clear All affordance in the section header and a confirmation-gated bulk-discard behavior.

## Impact

- `iHeard/Views/HomeView.swift`: Add Clear All button to `recentRecordingsSection` header, plus a `@State` confirmation alert and a `confirmationDialog`/`alert` modifier.
- `iHeard/ViewModels/RecordingStore.swift`: Add a `clearAllRecentRecordings()` method that reuses the existing per-item `discardRecording(id:)` logic to remove files and SwiftData records.
- No new dependencies. No changes to `InspectorView`, monitoring, or capture pipeline.
