import AVFoundation
import CoreMedia
import Foundation
import OSLog

final class AudioEncoder {
    private let logger = Logger(
        subsystem: "top.zeluyix.Heard",
        category: "Encoder"
    )

    private var assetWriter: AVAssetWriter?
    private var audioInput: AVAssetWriterInput?
    private var metadataItems: [AVMetadataItem] = []
    private var isOpen = false
    private(set) var totalFramesWritten: Int64 = 0

    private var bufferedSamples: [CMSampleBuffer] = []
    private let samplesLock = NSLock()

    private let useMemoryBuffer: Bool

    init(useMemoryBuffer: Bool = true) {
        self.useMemoryBuffer = useMemoryBuffer
    }

    func open(sampleRate: Float64 = 44100, channels: UInt32 = 2) throws {
        if useMemoryBuffer {
            samplesLock.withLock { bufferedSamples.removeAll() }
            totalFramesWritten = 0
            isOpen = true
        } else {
            fatalError(
                "File-based encoder requires a destination URL; use writeToFile instead for memory-buffer mode"
            )
        }
    }

    func setMetadata(_ items: [AVMetadataItem]) {
        metadataItems = items
    }

    func write(_ sampleBuffer: CMSampleBuffer) throws {
        guard isOpen else {
            logger.warning("Write called while encoder not open")
            return
        }

        if useMemoryBuffer {
            samplesLock.withLock {
                bufferedSamples.append(sampleBuffer)
            }
            totalFramesWritten += Int64(
                CMSampleBufferGetNumSamples(sampleBuffer)
            )
            return
        }

        guard let writer = assetWriter, let input = audioInput else {
            logger.warning("Missing writer/input in file mode")
            return
        }

        if writer.status == .failed {
            logger.error(
                "AssetWriter failed: \(writer.error?.localizedDescription ?? "unknown")"
            )
            throw writer.error ?? NSError(domain: "AudioEncoder", code: -4)
        }

        guard writer.status == .writing else { return }

        if input.isReadyForMoreMediaData {
            let success = input.append(sampleBuffer)
            if success {
                totalFramesWritten += Int64(
                    CMSampleBufferGetNumSamples(sampleBuffer)
                )
            } else {
                logger.error("Failed to append sample buffer")
            }
        }
    }

    func close() async throws {
        guard isOpen else { return }

        if useMemoryBuffer {
            isOpen = false
            let count = samplesLock.withLock { bufferedSamples.count }
            logger.info(
                "Memory encoder closed: \(self.totalFramesWritten) frames, \(count) buffers"
            )
            return
        }

        guard let input = audioInput, let writer = assetWriter else { return }

        input.markAsFinished()

        nonisolated(unsafe) let w = writer
        let finishResult = await withCheckedContinuation {
            (continuation: CheckedContinuation<Error?, Never>) in
            w.finishWriting {
                continuation.resume(returning: w.error)
            }
        }

        assetWriter = nil
        audioInput = nil
        isOpen = false

        if let error = finishResult {
            logger.error("Finish writing failed: \(error.localizedDescription)")
            throw error
        }

        logger.info("Encoder closed: \(self.totalFramesWritten) frames")
    }

    func writeToFile(url: URL) async throws {
        guard useMemoryBuffer else { return }

        let samples: [CMSampleBuffer] = samplesLock.withLock {
            let copy = bufferedSamples
            bufferedSamples.removeAll()
            return copy
        }

        guard !samples.isEmpty else {
            logger.warning("No samples to write")
            return
        }

        let firstSample = samples.first!
        let firstPTS = CMSampleBufferGetPresentationTimeStamp(firstSample)

        var sampleRate = Float64(44100)
        var channels = UInt32(2)
        if let formatDescription = CMSampleBufferGetFormatDescription(
            firstSample
        ),
            let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(
                formatDescription
            )
        {
            sampleRate = asbd.pointee.mSampleRate
            channels = asbd.pointee.mChannelsPerFrame
        }

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitDepthHintKey: 16,
        ]

        let writer = try AVAssetWriter(url: url, fileType: .m4a)
        let input = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: outputSettings
        )
        input.expectsMediaDataInRealTime = false

        guard writer.canAdd(input) else {
            throw NSError(
                domain: "AudioEncoder",
                code: -3,
                userInfo: [NSLocalizedDescriptionKey: "Cannot add audio input"]
            )
        }

        writer.add(input)
        if !metadataItems.isEmpty {
            writer.metadata = metadataItems
        }

        writer.startWriting()
        writer.startSession(atSourceTime: firstPTS)

        var frames: Int64 = 0
        for buf in samples {
            while !input.isReadyForMoreMediaData {
                usleep(1000)
            }
            if input.append(buf) {
                frames += Int64(CMSampleBufferGetNumSamples(buf))
            }
        }
        input.markAsFinished()

        try await withCheckedContinuation {
            (continuation: CheckedContinuation<Void, Never>) in
            writer.finishWriting {
                continuation.resume()
            }
        }

        if let error = writer.error {
            throw error
        }

        totalFramesWritten += frames
        logger.info("Flushed \(frames) frames to \(url.lastPathComponent)")

        guard !samples.isEmpty else {
            logger.warning("No samples to write")
            return
        }

        let writer = try AVAssetWriter(url: url, fileType: .m4a)

        let sampleBuffer = samples.first!

        var sampleRate = Float64(44100)
        var channels = UInt32(2)
        if let formatDescription = CMSampleBufferGetFormatDescription(
            sampleBuffer
        ),
            let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(
                formatDescription
            )
        {
            sampleRate = asbd.pointee.mSampleRate
            channels = asbd.pointee.mChannelsPerFrame
        }

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitDepthHintKey: 16,
        ]

        let input = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: outputSettings
        )
        input.expectsMediaDataInRealTime = false

        guard writer.canAdd(input) else {
            throw NSError(
                domain: "AudioEncoder",
                code: -3,
                userInfo: [NSLocalizedDescriptionKey: "Cannot add audio input"]
            )
        }

        writer.add(input)
        if !metadataItems.isEmpty {
            writer.metadata = metadataItems
        }

        let firstPTS = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        writer.startWriting()
        writer.startSession(atSourceTime: firstPTS)

        let flushQueue = DispatchQueue(
            label: "top.zeluyix.Heard.encoder.flush",
            qos: .userInitiated
        )

        let writeResult = await withCheckedContinuation {
            (continuation: CheckedContinuation<Error?, Never>) in
            final class Context: Sendable {
                let input: AVAssetWriterInput
                let writer: AVAssetWriter
                let samples: [CMSampleBuffer]
                var index = 0
                var framesWritten: Int64 = 0
                init(
                    input: AVAssetWriterInput,
                    writer: AVAssetWriter,
                    samples: [CMSampleBuffer]
                ) {
                    self.input = input
                    self.writer = writer
                    self.samples = samples
                }
            }
            let ctx = Context(input: input, writer: writer, samples: samples)
            ctx.input.requestMediaDataWhenReady(on: flushQueue) {
                while ctx.input.isReadyForMoreMediaData,
                    ctx.index < ctx.samples.count
                {
                    let buf = ctx.samples[ctx.index]
                    if ctx.input.append(buf) {
                        ctx.framesWritten += Int64(
                            CMSampleBufferGetNumSamples(buf)
                        )
                    }
                    ctx.index += 1
                }

                if ctx.index >= ctx.samples.count {
                    ctx.input.markAsFinished()
                    ctx.writer.finishWriting {
                        continuation.resume(returning: ctx.writer.error)
                    }
                }
            }
        }

        if let error = writeResult {
            logger.error("Flush to file failed: \(error.localizedDescription)")
            throw error
        }

        totalFramesWritten += framesWritten
        logger.info(
            "Flushed \(framesWritten) frames to \(url.lastPathComponent)"
        )
    }

    deinit {
        if isOpen && !useMemoryBuffer {
            let writer = assetWriter
            let input = audioInput
            input?.markAsFinished()
            writer?.finishWriting {}
        }
    }
}
