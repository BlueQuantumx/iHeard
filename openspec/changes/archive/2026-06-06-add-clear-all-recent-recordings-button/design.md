## Context

The Home view (`iHeard/Views/HomeView.swift`) renders a Recent Recordings card whose header currently shows only the "Recent Recordings" title and an optional count badge. Items can only be removed one at a time via the per-row `xmark.circle.fill` button, which calls `recordingStore.discardRecording(id:)`. The store already implements that path: it deletes the audio file from disk and removes the corresponding SwiftData `Recording` row, then drops the entry from `recentRecordings`.

There is no bulk-clear affordance, so cleaning up after a long session requires repeated taps. The proposal adds a "Clear All" header button plus a confirmation alert that reuses the existing discard path for every item.

## Goals / Non-Goals

**Goals:**
- Surface a "Clear All" button in the Recent Recordings section header that is visible only when the list is non-empty.
- Confirm intent via a native alert before deleting any files.
- Reuse the existing per-item `discardRecording(id:)` logic so file deletion and SwiftData cleanup stay consistent with the per-row xmark action.
- Clear `selectedRecording` if it points at a recording that gets discarded.

**Non-Goals:**
- No selective multi-select UI.
- No undo/redo after confirmation.
- No changes to capture, monitoring, or the Inspector panel beyond what the discard path already does.
- No new file system locations or new SwiftData model fields.

## Decisions

- **Native SwiftUI `.confirmationDialog` for the confirm step.** It is the idiomatic macOS HIG pattern for a destructive bulk action and matches the rest of the app's alert style. The dialog presents a destructive "Clear All" role and a "Cancel" role.
- **Header button styled as `.borderless` with a `trash` SF Symbol.** Keeps the visual weight of a tertiary destructive action next to the count badge, consistent with the existing per-row xmark button.
- **Reuse `recordingStore.discardRecording(id:)` in a loop.** This keeps file deletion and SwiftData cleanup in one place. The new helper `clearAllRecentRecordings()` snapshots the current IDs, then calls `discardRecording(id:)` for each. Because `discardRecording` already mutates `recentRecordings` in place, the loop empties the list as it runs.
- **Guard against `selectedRecording` pointing at a discarded item.** Mirror the per-row xmark behavior: after the bulk clear, if `selectedRecording` is no longer present in the store, set it to `nil`.
- **No new `@Published` state on the store.** The view owns the boolean for the confirmation dialog (`@State private var showClearAllConfirm = false`) since it is purely presentational.

### Alternatives considered

- **Iterate the list in the view and call `discardRecording` inline.** Rejected: keeps business logic in the view and duplicates file-deletion code. The store helper is cleaner.
- **Add a bulk SQL `DELETE` in `RecordingStore`.** Rejected: bypasses the existing file-deletion logic and risks orphaned files. The loop approach is safer.
- **Use a toolbar `Trash` button instead of a header button.** Rejected: places the action away from the list it affects and would feel like a global action rather than scoped to Recent Recordings.

## Risks / Trade-offs

- **[Long delete times if the list is large] → Iterate on the main actor but avoid blocking UI further.** The existing `discardRecording` is already `@MainActor`-bound and synchronous. For typical sizes (tens of items) this is fine. If the list grows to hundreds, the next iteration could move file deletion to a background task — not in scope here.
- **[User taps Clear All by accident] → Confirmation dialog.** The destructive role also tints the action red so the cost of mis-tap is high but the recovery (cancel) is one click.
- **[In-flight `selectedRecording` becomes dangling] → Clear `selectedRecording` after the loop** if it references a now-deleted `persistentID`, matching per-row discard behavior.
- **[Confirmed recordings that live in the album directory] → `discardRecording` is only invoked for items in the Recent Recordings list.** The store's `discardRecording` is already designed for unconfirmed Pending items; confirmed items in the Recent list are read-only placeholders. The bulk clear removes them from the list without touching album files, which is consistent with current behavior.

## Migration Plan

No data migration. No new entitlements. The change is additive:
- New `@MainActor` method `clearAllRecentRecordings()` on `RecordingStore`.
- New header button + `@State` confirmation flag on `HomeView.recentRecordingsSection`.

Rollback is simply reverting the two files; no persistent state changes.
