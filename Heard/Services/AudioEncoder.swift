import Foundation
import AVFoundation
import CoreMedia
import OSLog

final class AudioEncoder {
    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "Encoder")

    let fileURL: URL
    private var assetWriter: AVAssetWriter?
    private var audioInput: AVAssetWriterInput?
    private var metadataItems: [AVMetadataItem] = []
    private var isOpen = false
    private var sessionStarted = false
    private(set) var totalFramesWritten: Int64 = 0

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func open(sampleRate: Float64 = 44100, channels: UInt32 = 2) throws {
        let writer = try AVAssetWriter(url: fileURL, fileType: .m4a)

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitDepthHintKey: 16
        ]

        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: outputSettings)
        input.expectsMediaDataInRealTime = true

        guard writer.canAdd(input) else {
            throw NSError(domain: "AudioEncoder", code: -3,
                          userInfo: [NSLocalizedDescriptionKey: "Cannot add audio input to writer"])
        }

        writer.add(input)
        if !metadataItems.isEmpty {
            writer.metadata = metadataItems
        }
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        assetWriter = writer
        audioInput = input
        isOpen = true
        sessionStarted = false
        totalFramesWritten = 0
        logger.info("Encoder opened (AVAssetWriter): \(self.fileURL.lastPathComponent)")
    }

    func setMetadata(_ items: [AVMetadataItem]) {
        metadataItems = items
        assetWriter?.metadata = items
    }

    func write(_ sampleBuffer: CMSampleBuffer) throws {
        guard isOpen, let writer = assetWriter, let input = audioInput else {
            logger.warning("Write called while encoder not open")
            return
        }

        if writer.status == .failed {
            logger.error("AssetWriter failed: \(writer.error?.localizedDescription ?? "unknown")")
            throw writer.error ?? NSError(domain: "AudioEncoder", code: -4)
        }

        guard writer.status == .writing else { return }

        if input.isReadyForMoreMediaData {
            let success = input.append(sampleBuffer)
            if success {
                totalFramesWritten += Int64(CMSampleBufferGetNumSamples(sampleBuffer))
            } else {
                logger.error("Failed to append sample buffer")
            }
        }
    }

    func close() async throws {
        guard let input = audioInput, let writer = assetWriter else { return }

        input.markAsFinished()

        nonisolated(unsafe) let w = writer
        let finishResult = await withCheckedContinuation { (continuation: CheckedContinuation<Error?, Never>) in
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

        logger.info("Encoder closed: \(self.fileURL.lastPathComponent) (\(self.totalFramesWritten) frames)")
    }

    deinit {
        if isOpen {
            let writer = assetWriter
            let input = audioInput
            input?.markAsFinished()
            writer?.finishWriting {}
        }
    }
}
