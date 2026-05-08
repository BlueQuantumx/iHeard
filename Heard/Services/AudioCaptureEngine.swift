import Foundation
import ScreenCaptureKit
import CoreMedia
import OSLog

final class AudioCaptureEngine: NSObject {
    private let logger = Logger(subsystem: "top.zeluyix.Heard", category: "Capture")

    private(set) var isCapturing = false

    private var stream: SCStream?
    private let sampleQueue = DispatchQueue(label: "top.zeluyix.Heard.capture", qos: .userInitiated)

    var onSampleBuffer: ((CMSampleBuffer) -> Void)?
    var onError: ((Error) -> Void)?

    func startCapture() async throws {
        guard !isCapturing else { return }

        let content = try await SCShareableContent.current

        guard let display = content.displays.first else {
            throw NSError(domain: "AudioCapture", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "No display available for audio capture"])
        }

        let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])

        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = true

        let stream = SCStream(filter: filter, configuration: config, delegate: self)

        try stream.addStreamOutput(self, type: SCStreamOutputType.audio, sampleHandlerQueue: sampleQueue)
        try stream.addStreamOutput(self, type: SCStreamOutputType.screen, sampleHandlerQueue: sampleQueue)

        do {
            try await stream.startCapture()
        } catch {
            logger.error("SCStream.startCapture failed: \(error.localizedDescription)")
            if let scError = error as? SCStreamError {
                logger.error("SCStreamError code: \(scError.errorCode)")
            }
            throw error
        }

        self.stream = stream
        self.isCapturing = true
        logger.info("Audio capture started")
    }

    func stopCapture() async {
        guard let stream, isCapturing else { return }

        do {
            try await stream.stopCapture()
        } catch {
            logger.error("Failed to stop capture: \(error.localizedDescription)")
            onError?(error)
        }

        self.stream = nil
        self.isCapturing = false
        logger.info("Audio capture stopped")
    }
}

extension AudioCaptureEngine: SCStreamOutput {
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        onSampleBuffer?(sampleBuffer)
    }
}

extension AudioCaptureEngine: SCStreamDelegate {
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        logger.error("Stream stopped with error: \(error.localizedDescription)")
        DispatchQueue.main.async { [weak self] in
            self?.isCapturing = false
            self?.onError?(error)
        }
    }
}
