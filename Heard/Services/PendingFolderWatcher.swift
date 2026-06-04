import Foundation
import Combine
import OSLog

struct PendingFileState: Equatable {
    let fileName: String
    let filePath: String
    let creationDate: Date
    let fileSize: Int64
}

@MainActor
final class PendingFolderWatcher: ObservableObject {
    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "PendingFolderWatcher")

    @Published var fileStates: [PendingFileState] = []

    private var eventStream: FSEventStreamRef?
    private var contextPointer: UnsafeMutablePointer<FSEventStreamContext>?
    private var accessedURL: URL?
    private let queue = DispatchQueue(label: "top.zeluyix.Heard.PendingFolderWatcher", qos: .utility)

    func startWatching(libraryDirectory: URL) {
        stopWatching()

        let pendingDir = libraryDirectory.appendingPathComponent("Pending", isDirectory: true)

        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: pendingDir.path) {
            try? fileManager.createDirectory(at: pendingDir, withIntermediateDirectories: true)
        }

        guard libraryDirectory.startAccessingSecurityScopedResource() else {
            logger.error("Failed to access security-scoped resource for library")
            return
        }
        accessedURL = libraryDirectory

        let ctx = UnsafeMutablePointer<FSEventStreamContext>.allocate(capacity: 1)
        ctx.initialize(to: FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        ))
        contextPointer = ctx

        let pathsToWatch = [pendingDir.path] as CFArray

        let stream = FSEventStreamCreate(
            nil,
            PendingFolderWatcher.fsEventCallback,
            ctx,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.1,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        )

        guard let stream else {
            logger.error("Failed to create FSEventStream")
            ctx.deallocate()
            contextPointer = nil
            libraryDirectory.stopAccessingSecurityScopedResource()
            accessedURL = nil
            return
        }

        eventStream = stream
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)

        Task { @MainActor in
            self.scanPendingDirectory(pendingDir: pendingDir)
        }

        logger.info("Started watching: \(pendingDir.path)")
    }

    func stopWatching() {
        if let stream = eventStream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            eventStream = nil
        }

        if let ctx = contextPointer {
            ctx.deinitialize(count: 1)
            ctx.deallocate()
            contextPointer = nil
        }

        if let url = accessedURL {
            url.stopAccessingSecurityScopedResource()
            accessedURL = nil
        }

        Task { @MainActor in
            self.fileStates = []
        }

        logger.info("Stopped watching")
    }

    private static let fsEventCallback: FSEventStreamCallback = { _, clientCallBackInfo, numEvents, eventPaths, eventFlags, _ in
        guard let info = clientCallBackInfo else { return }
        let watcher = Unmanaged<PendingFolderWatcher>.fromOpaque(info).takeUnretainedValue()

        guard let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] else { return }

        var added: [String] = []
        var removed: [String] = []

        for i in 0..<numEvents {
            let path = paths[i]
            let flags = eventFlags[i]

            guard path.hasSuffix(".m4a") else { continue }

            let isCreated = flags & UInt32(kFSEventStreamEventFlagItemCreated) != 0
            let isRemoved = flags & UInt32(kFSEventStreamEventFlagItemRemoved) != 0
            let isRenamed = flags & UInt32(kFSEventStreamEventFlagItemRenamed) != 0
            let mustScan = flags & UInt32(kFSEventStreamEventFlagMustScanSubDirs) != 0

            if mustScan {
                Task { @MainActor in
                    watcher.rescanAll()
                }
                return
            }

            if isRemoved || isRenamed {
                removed.append(path)
            } else if isCreated {
                added.append(path)
            }
        }

        if !removed.isEmpty || !added.isEmpty {
            Task { @MainActor in
                watcher.applyChanges(added: added, removed: removed)
            }
        }
    }

    private func applyChanges(added: [String], removed: [String]) {
        var states = fileStates

        for path in removed {
            states.removeAll { $0.filePath == path }
        }

        let fileManager = FileManager.default
        for path in added {
            guard fileManager.fileExists(atPath: path) else { continue }
            if states.contains(where: { $0.filePath == path }) { continue }

            let url = URL(fileURLWithPath: path)
            let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            let state = PendingFileState(
                fileName: url.lastPathComponent,
                filePath: path,
                creationDate: resourceValues?.creationDate ?? Date(),
                fileSize: Int64(resourceValues?.fileSize ?? 0)
            )
            states.append(state)
        }

        states.sort { $0.creationDate > $1.creationDate }
        fileStates = states
    }

    private func rescanAll() {
        guard let stream = eventStream else { return }
        let paths = FSEventStreamCopyPathsBeingWatched(stream) as? [String] ?? []
        guard let pendingPath = paths.first else { return }
        scanPendingDirectory(pendingDir: URL(fileURLWithPath: pendingPath, isDirectory: true))
    }

    private func scanPendingDirectory(pendingDir: URL) {
        let fileManager = FileManager.default
        guard let fileURLs = try? fileManager.contentsOfDirectory(
            at: pendingDir,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var states: [PendingFileState] = []
        for fileURL in fileURLs where fileURL.pathExtension == "m4a" {
            let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            let state = PendingFileState(
                fileName: fileURL.lastPathComponent,
                filePath: fileURL.path,
                creationDate: resourceValues?.creationDate ?? Date(),
                fileSize: Int64(resourceValues?.fileSize ?? 0)
            )
            states.append(state)
        }

        states.sort { $0.creationDate > $1.creationDate }
        fileStates = states
    }
}
