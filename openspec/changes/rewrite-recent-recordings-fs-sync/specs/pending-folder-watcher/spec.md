## ADDED Requirements

### Requirement: Directory monitoring with FSEventStream
The system SHALL monitor the active library's `Pending/` directory for file system changes using `FSEventStream`. The stream SHALL use `kFSEventStreamCreateFlagFileEvents` for file-level granularity and a latency of ~0.1s for event coalescing.

#### Scenario: Watcher starts on library selection
- **WHEN** a library is selected via `selectLibrary()`
- **THEN** the system creates an `FSEventStream` on `<library>/Pending/` that receives file paths and event flags for each change

#### Scenario: Watcher stops on library change
- **WHEN** the user selects a different library or the app deallocates
- **THEN** the system calls `FSEventStreamStop`, `FSEventStreamInvalidate`, and `FSEventStreamRelease` on the existing stream, and stops accessing the security-scoped resource

#### Scenario: Pending directory does not exist
- **WHEN** the watcher is started and the `Pending/` directory does not exist on disk
- **THEN** the system SHALL create the `Pending/` directory before creating the FSEventStream

### Requirement: File state reconciliation from event paths
The system SHALL use the file paths and event flags from `FSEventStream` callbacks to add, remove, or update entries in the published state array. The system SHALL fall back to a full directory scan on initial startup or when `kFSEventStreamEventFlagMustScanSubDirs` is set.

#### Scenario: New file appears in Pending
- **WHEN** a `.m4a` file is created in the `Pending/` directory (by the app or externally)
- **THEN** the FSEventStream callback receives the file path with `kFSEventStreamEventFlagItemCreated`, and the system adds the entry to the published state array

#### Scenario: File removed from Pending
- **WHEN** a `.m4a` file is deleted from or moved out of the `Pending/` directory
- **THEN** the FSEventStream callback receives the file path with `kFSEventStreamEventFlagItemRemoved`, and the system removes the entry from the published state array

#### Scenario: Events coalesced by latency
- **WHEN** multiple file system events occur within the 0.1s latency window
- **THEN** the FSEventStream batches them into a single callback with multiple paths, and the system processes all of them in one update cycle

### Requirement: Published file list
The system SHALL expose the current `Pending/` directory contents as a `@Published` property containing an array of file state structs. Each struct SHALL include the file name, absolute path, creation date, and file size.

#### Scenario: File list reflects disk state
- **WHEN** the `Pending/` directory contains files A, B, and C
- **THEN** the published array contains exactly three entries corresponding to A, B, and C

#### Scenario: Empty Pending directory
- **WHEN** the `Pending/` directory contains no `.m4a` files
- **THEN** the published array is empty

### Requirement: Security-scoped resource access
The system SHALL call `startAccessingSecurityScopedResource()` before creating the `FSEventStream` and `stopAccessingSecurityScopedResource()` after stopping it.

#### Scenario: Sandboxed app access
- **WHEN** the library directory was obtained via a security-scoped bookmark
- **THEN** the system accesses the security-scoped resource for the duration of the watcher's lifetime
