import Foundation
import OSLog

struct NowPlayingInfo {
    let bundleIdentifier: String?
    let title: String?
    let artist: String?
    let album: String?
    let duration: TimeInterval?
    let elapsedTime: TimeInterval?
    let isPlaying: Bool
    let contentItemIdentifier: String?
    let uniqueIdentifier: String?
    let timestamp: Date

    var trackIdentifier: String {
        if let cid = contentItemIdentifier { return cid }
        if let uid = uniqueIdentifier { return uid }
        let parts = [title, artist, album].compactMap { $0 }
        return parts.isEmpty ? "unknown" : parts.joined(separator: "|")
    }
}

final class NowPlayingMonitor {
    static let shared = NowPlayingMonitor()

    private let logger = Logger(
        subsystem: "top.zeluyix.Heard",
        category: "NowPlaying"
    )

    private(set) var currentInfo: NowPlayingInfo?
    private(set) var isRunning = false

    private var process: Process?
    private var stdoutPipe: Pipe?
    private var stderrPipe: Pipe?
    private var buffer = ""
    private var currentState: [String: Any] = [:]
    private var lastTrackIdentifier: String?
    private var hasInitialTrack = false
    private var pendingNotifyWorkItem: DispatchWorkItem?
    private var pendingIsNewTrack = false

    struct ObserverToken {
        fileprivate let id = UUID()
    }

    private var infoObservers: [(UUID, (NowPlayingInfo) -> Void)] = []
    private var trackChangeObservers: [(UUID, (NowPlayingInfo) -> Void)] = []

    private let queue = DispatchQueue(
        label: "top.zeluyix.Heard.monitor",
        qos: .utility
    )
    private let notifyQueue = DispatchQueue.main

    func start() {
        guard !isRunning else { return }

        guard let resourcesURL = Bundle.main.resourceURL else {
            logger.error("Cannot find bundle resource URL")
            return
        }

        let perlScriptURL = resourcesURL.appendingPathComponent(
            "mediaremote-adapter.pl"
        )
        let frameworkURL = resourcesURL.appendingPathComponent(
            "MediaRemoteAdapter.framework"
        )

        guard FileManager.default.fileExists(atPath: perlScriptURL.path) else {
            logger.error("Perl script not found at \(perlScriptURL.path)")
            return
        }

        guard FileManager.default.fileExists(atPath: frameworkURL.path) else {
            logger.error("Framework not found at \(frameworkURL.path)")
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [
            perlScriptURL.path,
            frameworkURL.path,
            "stream",
            "--no-artwork",
        ]

        let pipe = Pipe()
        process.standardOutput = pipe

        let readHandle = pipe.fileHandleForReading
        readHandle.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            if let string = String(data: data, encoding: .utf8) {
                self.processOutput(string)
            }
        }

        let errPipe = Pipe()
        process.standardError = errPipe
        errPipe.fileHandleForReading.readabilityHandler = {
            [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            if let string = String(data: data, encoding: .utf8) {
                self.logger.warning(
                    "Monitor stderr: \(string.trimmingCharacters(in: .whitespacesAndNewlines))"
                )
            }
        }

        process.terminationHandler = { [weak self] proc in
            let reason = proc.terminationReason
            let status = proc.terminationStatus
            self?.logger.warning(
                "Monitor process exited: reason=\(reason.rawValue) status=\(status)"
            )
            DispatchQueue.main.async {
                self?.isRunning = false
            }
        }

        do {
            try process.run()
            self.process = process
            self.stdoutPipe = pipe
            self.stderrPipe = errPipe
            self.isRunning = true
            logger.info("NowPlaying monitor started via perl stream")
        } catch {
            logger.error(
                "Failed to start monitor process: \(error.localizedDescription)"
            )
        }
    }

    func stop() {
        process?.terminationHandler = nil
        process?.terminate()
        stdoutPipe?.fileHandleForReading.readabilityHandler = nil
        stdoutPipe = nil
        stderrPipe?.fileHandleForReading.readabilityHandler = nil
        stderrPipe = nil
        process = nil
        isRunning = false
        buffer = ""
        currentState = [:]
        hasInitialTrack = false
        lastTrackIdentifier = nil
        logger.info("NowPlaying monitor stopped")
    }

    func addInfoObserver(_ handler: @escaping (NowPlayingInfo) -> Void)
        -> ObserverToken
    {
        let token = ObserverToken()
        infoObservers.append((token.id, handler))
        return token
    }

    func addTrackChangeObserver(_ handler: @escaping (NowPlayingInfo) -> Void)
        -> ObserverToken
    {
        let token = ObserverToken()
        trackChangeObservers.append((token.id, handler))
        return token
    }

    func removeObserver(_ token: ObserverToken) {
        infoObservers.removeAll { $0.0 == token.id }
        trackChangeObservers.removeAll { $0.0 == token.id }
    }

    func removeAllObservers() {
        infoObservers.removeAll()
        trackChangeObservers.removeAll()
    }

    private func processOutput(_ string: String) {
        logger.debug("\(string)")
        buffer.append(string)
        let lines = buffer.components(separatedBy: "\n")
        buffer = lines.last ?? ""

        for line in lines.dropLast() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            parseLine(trimmed)
        }
    }

    private func parseLine(_ line: String) {
        guard let data = line.data(using: .utf8) else { return }

        do {
            guard
                let json = try JSONSerialization.jsonObject(with: data)
                    as? [String: Any]
            else { return }

            let type = json["type"] as? String
            guard type == nil || type == "data" else { return }

            let diff = json["diff"] as? Bool ?? false

            
            guard let payload = json["payload"] as? [String: Any] else {
                fatalError("No payload in output!")
            }

            let mergedState: [String: Any]
            if diff && !currentState.isEmpty {
                let prev = currentState
                mergedState = mergeDiff(payload, into: prev)
                let changed = changedKeys(in: payload, from: prev)
                if !changed.isEmpty {
                    logger.info("[diff] \(changed)")
                }
            } else {
                mergedState = payload
            }
            currentState = mergedState

            let info = extractInfo(from: mergedState)

            let trackId = info.trackIdentifier
            let isNewTrack =
                trackId != lastTrackIdentifier && trackId != "unknown"
            if trackId != lastTrackIdentifier {
                lastTrackIdentifier = trackId
            }

            pendingNotifyWorkItem?.cancel()
            pendingIsNewTrack = pendingIsNewTrack || isNewTrack

            let workItem = DispatchWorkItem { [weak self] in
                guard let self else { return }
                let latest = self.currentInfo ?? info
                self.currentInfo = latest
                let isNew = self.pendingIsNewTrack
                self.pendingIsNewTrack = false

                let observers = self.infoObservers
                for (_, observer) in observers {
                    observer(latest)
                }

                if isNew {
                    if self.hasInitialTrack {
                        let trackObservers = self.trackChangeObservers
                        for (_, observer) in trackObservers {
                            observer(latest)
                        }
                        self.logger.info(
                            "Track changed: '\(latest.title ?? "?")' by \(latest.artist ?? "?")"
                        )
                    } else {
                        self.hasInitialTrack = true
                        self.logger.info(
                            "Initial track: '\(latest.title ?? "?")' by \(latest.artist ?? "?") | playing: \(latest.isPlaying)"
                        )
                    }
                } else if latest.title != nil || latest.artist != nil {
                    if diff {
                        let changed = self.changedKeys(
                            in: payload,
                            from: self.currentState
                        )
                        if !changed.isEmpty {
                            self.logger.info("[diff] \(changed)")
                        }
                    }
                }
            }
            pendingNotifyWorkItem = workItem
            notifyQueue.asyncAfter(deadline: .now() + 0.1, execute: workItem)
        } catch {
            // skip unparseable lines
        }
    }

    private func changedKeys(in diff: [String: Any], from state: [String: Any])
        -> String
    {
        var parts: [String] = []
        for (key, value) in diff {
            let old = state[key]
            if value is NSNull {
                parts.append("\(key):removed")
            } else if let old {
                parts.append("\(key):\(old)→\(value)")
            } else {
                parts.append("\(key):nil→\(value)")
            }
        }
        return parts.joined(separator: " | ")
    }

    private func mergeDiff(_ diff: [String: Any], into state: [String: Any])
        -> [String: Any]
    {
        var updated = state

        for (key, value) in diff {
            if value is NSNull {

                updated.removeValue(forKey: key)
            } else {
                updated[key] = value
            }
        }

        return updated
    }

    private func extractInfo(from dict: [String: Any]) -> NowPlayingInfo {
        return NowPlayingInfo(
            bundleIdentifier: dict["bundleIdentifier"] as? String,
            title: dict["title"] as? String,
            artist: dict["artist"] as? String,
            album: dict["album"] as? String,
            duration: dict["duration"] as? TimeInterval,
            elapsedTime: dict["elapsedTime"] as? TimeInterval,
            isPlaying: (dict["playing"] as? Bool) ?? false,
            contentItemIdentifier: dict["contentItemIdentifier"] as? String,
            uniqueIdentifier: dict["uniqueIdentifier"] as? String,
            timestamp: Date()
        )
    }

    deinit {
        stop()
    }
}
