## 1. AudioCaptureEngine

- [x] 1.1 Replace `DispatchQueue.main.async { [weak self] in self?.onError?(error) }` with `Task { @MainActor [weak self] in self?.onError?(error) }` in `reportError(status:operation:)` at line 328

## 2. NowPlayingMonitor

- [x] 2.1 Replace `DispatchQueue.main.async { self?.isRunning = false }` with `Task { @MainActor [weak self] in self?.isRunning = false }` in `start()` termination handler at line 134

## 3. Verification

- [x] 3.1 Build the project and confirm zero compile errors
- [x] 3.2 Run `iHeardTests` suite to confirm no regressions (pre-existing `TrackRetentionPolicy.evaluate()` test failure — unrelated to this change)
