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

    // `elapsedTime` is the playback position at `timestamp`, not necessarily "now".
    func estimatedElapsedTime(at referenceDate: Date = Date()) -> TimeInterval? {
        guard let elapsedTime else { return nil }

        let effectiveElapsed: TimeInterval
        if isPlaying {
            effectiveElapsed = elapsedTime + max(0, referenceDate.timeIntervalSince(timestamp))
        } else {
            effectiveElapsed = elapsedTime
        }

        let clampedElapsed = max(0, effectiveElapsed)
        if let duration, duration > 0 {
            return min(clampedElapsed, duration)
        }
        return clampedElapsed
    }
}

final class NowPlayingMonitor {
    static let shared = NowPlayingMonitor()

    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "NowPlaying")

    private(set) var currentInfo: NowPlayingInfo?
    private(set) var isRunning = false

    private var process: Process?
    private var stdoutPipe: Pipe?
    private var stderrPipe: Pipe?
    private var buffer = ""
    private var currentState: [String: Any] = [:]
    private var lastTrackIdentifier: String?
    private var hasInitialTrack = false

    struct ObserverToken {
        fileprivate let id = UUID()
    }

    private var infoObservers: [(UUID, (NowPlayingInfo) -> Void)] = []
    private var trackChangeObservers: [(UUID, (NowPlayingInfo) -> Void)] = []

    private let notifyQueue = DispatchQueue.main
    private let iso8601Formatter = ISO8601DateFormatter()

    func start() {
        guard !isRunning else { return }

        guard let resourcesURL = Bundle.main.resourceURL else {
            logger.error("Cannot find bundle resource URL")
            return
        }

        let perlScriptURL = resourcesURL.appendingPathComponent("mediaremote-adapter.pl")
        let frameworkURL = resourcesURL.appendingPathComponent("MediaRemoteAdapter.framework")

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
            "--no-artwork"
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
        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            if let string = String(data: data, encoding: .utf8) {
                self.logger.warning("Monitor stderr: \(string.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
        }

        process.terminationHandler = { [weak self] proc in
            let reason = proc.terminationReason
            let status = proc.terminationStatus
            self?.logger.warning("Monitor process exited: reason=\(reason.rawValue) status=\(status)")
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
            logger.error("Failed to start monitor process: \(error.localizedDescription)")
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

    func addInfoObserver(_ handler: @escaping (NowPlayingInfo) -> Void) -> ObserverToken {
        let token = ObserverToken()
        infoObservers.append((token.id, handler))
        return token
    }

    func addTrackChangeObserver(_ handler: @escaping (NowPlayingInfo) -> Void) -> ObserverToken {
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
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

            let type = json["type"] as? String
            guard type == nil || type == "data" else { return }

            let diff = json["diff"] as? Bool ?? false

            let payload: [String: Any]
            if let p = json["payload"] as? [String: Any] {
                payload = p
            } else {
                payload = json
            }

            let mergedState: [String: Any]
            if diff && !currentState.isEmpty {
                let prev = currentState
                mergedState = mergeDiff(payload, into: prev)
                let changed = diffDesc(payload, from: prev)
                if !changed.isEmpty {
                    logger.info("[diff] \(changed)")
                }
            } else {
                mergedState = payload
            }
            currentState = mergedState

            let info = extractInfo(from: mergedState)

            let trackId = info.trackIdentifier
            let isNewTrack = trackId != lastTrackIdentifier && trackId != "unknown"
            if trackId != lastTrackIdentifier {
                lastTrackIdentifier = trackId
            }

            notifyQueue.async { [weak self] in
                guard let self else { return }
                self.currentInfo = info

                let observers = self.infoObservers
                for (_, observer) in observers {
                    observer(info)
                }

                if isNewTrack {
                    if self.hasInitialTrack {
                        let trackObservers = self.trackChangeObservers
                        for (_, observer) in trackObservers {
                            observer(info)
                        }
                        self.logger.info("Track changed: '\(info.title ?? "?")' by \(info.artist ?? "?")")
                    } else {
                        self.hasInitialTrack = true
                        self.logger.info("Initial track: '\(info.title ?? "?")' by \(info.artist ?? "?") | playing: \(info.isPlaying)")
                    }
                }
            }
        } catch {
            // skip unparseable lines
        }
    }

    private func mergeDiff(_ diff: [String: Any], into state: [String: Any]) -> [String: Any] {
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

    private func diffDesc(_ diff: [String: Any], from state: [String: Any]) -> String {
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
            timestamp: extractTimestamp(from: dict)
        )
    }

    private func extractTimestamp(from dict: [String: Any]) -> Date {
        if let rawMicros = dict["timestampEpochMicros"] as? NSNumber,
           let date = dateFromRawTimestamp(rawMicros.doubleValue, defaultUnit: .microseconds) {
            return date
        }

        if let rawTimestamp = dict["timestamp"] as? NSNumber,
           let date = dateFromRawTimestamp(rawTimestamp.doubleValue, defaultUnit: .seconds) {
            return date
        }

        if let timestampString = dict["timestamp"] as? String,
           let date = dateFromTimestampString(timestampString) {
            return date
        }

        return Date()
    }

    private func dateFromTimestampString(_ raw: String) -> Date? {
        if let date = iso8601Formatter.date(from: raw) {
            return date
        }

        if let numericValue = Double(raw) {
            return dateFromRawTimestamp(numericValue, defaultUnit: .seconds)
        }

        return nil
    }

    private func dateFromRawTimestamp(_ raw: Double, defaultUnit: TimestampUnit) -> Date? {
        guard raw.isFinite, raw > 0 else { return nil }

        let seconds: Double
        switch inferredTimestampUnit(for: raw, defaultUnit: defaultUnit) {
        case .seconds:
            seconds = raw
        case .milliseconds:
            seconds = raw / 1_000
        case .microseconds:
            seconds = raw / 1_000_000
        case .nanoseconds:
            seconds = raw / 1_000_000_000
        }

        return Date(timeIntervalSince1970: seconds)
    }

    private func inferredTimestampUnit(for raw: Double, defaultUnit: TimestampUnit) -> TimestampUnit {
        switch raw {
        case 100_000_000_000_000_000...:
            return .nanoseconds
        case 100_000_000_000_000...:
            return .microseconds
        case 100_000_000_000...:
            return .milliseconds
        case 1_000_000_000...:
            return defaultUnit
        default:
            return defaultUnit
        }
    }

    private enum TimestampUnit {
        case seconds
        case milliseconds
        case microseconds
        case nanoseconds
    }

    deinit {
        stop()
    }
}
