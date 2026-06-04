## Why

The codebase uses `DispatchQueue.main.async` in two locations to hop back to the main thread after background work. Since the project targets modern Swift concurrency (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`), these legacy GCD calls should be replaced with structured concurrency primitives (`MainActor.run` / `Task { @MainActor in }`) for consistency, better safety guarantees, and alignment with the project's concurrency model.

## What Changes

- Replace `DispatchQueue.main.async { [weak self] in self?.onError?(error) }` with `Task { @MainActor [weak self] in self?.onError?(error) }` in `AudioCaptureEngine.swift`
- Replace `DispatchQueue.main.async { self?.isRunning = false }` with `Task { @MainActor [weak self] in self?.isRunning = false }` in `NowPlayingMonitor.swift`

## Capabilities

### New Capabilities
- None — this is a pure implementation detail change with no new user-facing capabilities.

### Modified Capabilities
- None — no spec-level behavior is changing.

## Impact

- **Affected files**: `iHeard/Services/AudioCaptureEngine.swift:328`, `iHeard/Services/NowPlayingMonitor.swift:134`
- **No API changes**, no breaking changes
- **No dependency changes**
