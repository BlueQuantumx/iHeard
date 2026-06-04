## Context

The project uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and `SWIFT_APPROACHABLE_CONCURRENCY = YES`, establishing structured concurrency as the project's concurrency model. However, two locations still use legacy Grand Central Dispatch (`DispatchQueue.main.async`) to return to the main thread:

- `AudioCaptureEngine.swift:328` — error callback dispatch after a capture failure
- `NowPlayingMonitor.swift:134` — marking `isRunning = false` after monitor process termination

These are the only two remaining `DispatchQueue.main` calls in the codebase (outside of file I/O operations).

## Goals / Non-Goals

**Goals:**
- Replace all `DispatchQueue.main.async` calls with structured concurrency equivalents
- Maintain identical behavior — no functional changes
- Align all threading code with the project's `@MainActor`-default isolation model

**Non-Goals:**
- Refactoring unrelated concurrency patterns
- Adding `@MainActor` annotations to classes that don't already have them
- Changing any other GCD usage (`DispatchQueue` for serial queues is unrelated)

## Decisions

### Decision 1: Use `Task { @MainActor in }` over `await MainActor.run`

**Chosen**: `Task { @MainActor [weak self] in ... }` for both locations.

**Alternatives considered**:
- `await MainActor.run { ... }`: Requires the calling context to be `async`, which neither call site is.
- `@MainActor` method extraction: Over-engineering for a 1-line dispatch; adds indirection without benefit.

Both call sites are synchronous callbacks where `self` could be deallocated, so `[weak self]` capture is preserved.

### Decision 2: Keep `DispatchQueue.main` for `PendingFolderWatcher` Combine pipeline

Not changed. The `.receive(on: DispatchQueue.main)` in `LibraryViewModel.swift:35` and `RecordingViewModel.swift:67` is a Combine pattern for publisher scheduling, not a direct thread hop. This is standard Combine idiom and not in scope.

## Risks / Trade-offs

- **No risk of behavior change**: `Task { @MainActor in }` semantically identical to `DispatchQueue.main.async` for these single-statement bodies.
- **Slight overhead**: `Task` creates a new unstructured task, while `DispatchQueue.main.async` enqueues a block. For these infrequent callbacks (error reporting, process termination), the overhead is negligible.
