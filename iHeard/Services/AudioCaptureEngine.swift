import CoreAudio
import CoreMedia
import Foundation
import OSLog

final class AudioCaptureEngine: NSObject {
    private let logger = Logger(
        subsystem: "top.zeluyix.iHeard",
        category: "Capture"
    )

    private(set) var isCapturing = false

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var audioFormatDescription: CMAudioFormatDescription?

    private let sampleQueue = DispatchQueue(
        label: "top.zeluyix.iHeard.capture",
        qos: .userInitiated
    )

    var onSampleBuffer: ((CMSampleBuffer) -> Void)?
    var onError: ((Error) -> Void)?

    func startCapture() async throws {
        guard !isCapturing else { return }

        guard #available(macOS 14.2, *) else {
            throw captureError(
                code: -1,
                description:
                    "Core Audio process taps require macOS 14.2 or later"
            )
        }

        do {
            try createTap()
            try createIOProc()
            try startDevice()
        } catch {
            cleanup()
            throw error
        }

        isCapturing = true
        logger.info("Core Audio tap capture started")
    }

    func stopCapture() async {
        guard
            isCapturing || tapID != kAudioObjectUnknown
                || aggregateDeviceID != kAudioObjectUnknown
        else {
            return
        }

        cleanup()
        isCapturing = false
        logger.info("Core Audio tap capture stopped")
    }
}

extension AudioCaptureEngine {
    fileprivate func createTap() throws {
        let tapDescription = CATapDescription(
            stereoGlobalTapButExcludeProcesses: [])
        tapDescription.name = "iHeard System Audio"
        tapDescription.isPrivate = true
        tapDescription.muteBehavior = .unmuted

        var newTapID = AudioObjectID(kAudioObjectUnknown)
        try check(
            AudioHardwareCreateProcessTap(tapDescription, &newTapID),
            "AudioHardwareCreateProcessTap"
        )

        tapID = newTapID
        try loadTapFormat()

        try createAggregateDevice(tapUID: tapDescription.uuid.uuidString)
    }

    fileprivate func createAggregateDevice(tapUID: String) throws {
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "iHeard Audio Capture",
            kAudioAggregateDeviceUIDKey:
                "top.zeluyix.iHeard.capture.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: tapUID,
                    kAudioSubTapDriftCompensationKey: true,
                ]
            ],
        ]

        var newAggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        try check(
            AudioHardwareCreateAggregateDevice(
                aggregateDescription as CFDictionary,
                &newAggregateDeviceID
            ),
            "AudioHardwareCreateAggregateDevice"
        )
        aggregateDeviceID = newAggregateDeviceID
    }

    fileprivate func createIOProc() throws {
        try check(
            AudioDeviceCreateIOProcIDWithBlock(
                &ioProcID,
                aggregateDeviceID,
                sampleQueue
            ) {
                [weak self] _, inputData, inputTime, _, _ in
                self?.handleAudio(inputData: inputData, inputTime: inputTime)
            },
            "AudioDeviceCreateIOProcIDWithBlock"
        )
    }

    fileprivate func startDevice() throws {
        guard let ioProcID else {
            throw captureError(
                code: -2,
                description: "Missing Core Audio IOProc"
            )
        }

        try check(
            AudioDeviceStart(aggregateDeviceID, ioProcID),
            "AudioDeviceStart"
        )
    }

    fileprivate func cleanup() {
        if let ioProcID {
            if aggregateDeviceID != kAudioObjectUnknown {
                let stopStatus = AudioDeviceStop(aggregateDeviceID, ioProcID)
                if stopStatus != noErr {
                    logger.error("AudioDeviceStop failed: \(stopStatus)")
                }

                let destroyIOProcStatus = AudioDeviceDestroyIOProcID(
                    aggregateDeviceID,
                    ioProcID
                )
                if destroyIOProcStatus != noErr {
                    logger.error(
                        "AudioDeviceDestroyIOProcID failed: \(destroyIOProcStatus)"
                    )
                }
            }
            self.ioProcID = nil
        }

        if aggregateDeviceID != kAudioObjectUnknown {
            let destroyAggregateStatus = AudioHardwareDestroyAggregateDevice(
                aggregateDeviceID
            )
            if destroyAggregateStatus != noErr {
                logger.error(
                    "AudioHardwareDestroyAggregateDevice failed: \(destroyAggregateStatus)"
                )
            }
            aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        }

        if tapID != kAudioObjectUnknown {
            let destroyTapStatus = AudioHardwareDestroyProcessTap(tapID)
            if destroyTapStatus != noErr {
                logger.error(
                    "AudioHardwareDestroyProcessTap failed: \(destroyTapStatus)"
                )
            }
            tapID = AudioObjectID(kAudioObjectUnknown)
        }

        audioFormatDescription = nil
    }

    fileprivate func loadTapFormat() throws {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var streamDescription = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)

        try check(
            AudioObjectGetPropertyData(
                tapID,
                &address,
                0,
                nil,
                &size,
                &streamDescription
            ),
            "AudioObjectGetPropertyData(kAudioTapPropertyFormat)"
        )

        var formatDescription: CMAudioFormatDescription?
        try check(
            CMAudioFormatDescriptionCreate(
                allocator: kCFAllocatorDefault,
                asbd: &streamDescription,
                layoutSize: 0,
                layout: nil,
                magicCookieSize: 0,
                magicCookie: nil,
                extensions: nil,
                formatDescriptionOut: &formatDescription
            ),
            "CMAudioFormatDescriptionCreate"
        )

        audioFormatDescription = formatDescription
    }

    fileprivate func handleAudio(
        inputData: UnsafePointer<AudioBufferList>,
        inputTime: UnsafePointer<AudioTimeStamp>
    ) {
        guard let formatDescription = audioFormatDescription,
            let streamDescription =
                CMAudioFormatDescriptionGetStreamBasicDescription(
                    formatDescription
                )?.pointee
        else {
            return
        }

        let sampleCount = inputData.pointee.sampleCount(
            using: streamDescription
        )
        guard sampleCount > 0 else { return }

        let presentationTimeStamp = presentationTime(
            for: inputTime.pointee,
            sampleRate: streamDescription.mSampleRate
        )

        var timing = CMSampleTimingInfo(
            duration: CMTime(
                value: 1,
                timescale: CMTimeScale(streamDescription.mSampleRate)
            ),
            presentationTimeStamp: presentationTimeStamp,
            decodeTimeStamp: .invalid
        )
        var sampleBuffer: CMSampleBuffer?
        let createStatus = CMSampleBufferCreate(
            allocator: kCFAllocatorDefault,
            dataBuffer: nil,
            dataReady: false,
            makeDataReadyCallback: nil,
            refcon: nil,
            formatDescription: formatDescription,
            sampleCount: sampleCount,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleSizeEntryCount: 0,
            sampleSizeArray: nil,
            sampleBufferOut: &sampleBuffer
        )
        guard createStatus == noErr, let sampleBuffer else {
            reportError(status: createStatus, operation: "CMSampleBufferCreate")
            return
        }

        let dataStatus = CMSampleBufferSetDataBufferFromAudioBufferList(
            sampleBuffer,
            blockBufferAllocator: kCFAllocatorDefault,
            blockBufferMemoryAllocator: kCFAllocatorDefault,
            flags: 0,
            bufferList: inputData
        )
        guard dataStatus == noErr else {
            reportError(
                status: dataStatus,
                operation: "CMSampleBufferSetDataBufferFromAudioBufferList"
            )
            return
        }

        let readyStatus = CMSampleBufferSetDataReady(sampleBuffer)
        guard readyStatus == noErr else {
            reportError(
                status: readyStatus,
                operation: "CMSampleBufferSetDataReady"
            )
            return
        }

        onSampleBuffer?(sampleBuffer)
    }

    fileprivate func presentationTime(
        for timeStamp: AudioTimeStamp,
        sampleRate: Float64
    ) -> CMTime {
        if timeStamp.mFlags.contains(.sampleTimeValid),
            timeStamp.mSampleTime.isFinite
        {
            return CMTime(
                value: CMTimeValue(timeStamp.mSampleTime),
                timescale: CMTimeScale(sampleRate)
            )
        }

        if timeStamp.mFlags.contains(.hostTimeValid) {
            return CMClockMakeHostTimeFromSystemUnits(timeStamp.mHostTime)
        }

        return CMClockGetTime(CMClockGetHostTimeClock())
    }

    fileprivate func reportError(status: OSStatus, operation: String) {
        let error = captureError(
            code: Int(status),
            description: "\(operation) failed with status \(status)"
        )
        logger.error("\(operation) failed: \(status)")
        DispatchQueue.main.async { [weak self] in
            self?.onError?(error)
        }
    }

    fileprivate func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else {
            throw captureError(
                code: Int(status),
                description: "\(operation) failed with status \(status)"
            )
        }
    }

    fileprivate func captureError(code: Int, description: String) -> NSError {
        NSError(
            domain: "AudioCapture",
            code: code,
            userInfo: [NSLocalizedDescriptionKey: description]
        )
    }
}

extension AudioBufferList {
    fileprivate func sampleCount(
        using streamDescription: AudioStreamBasicDescription
    ) -> CMItemCount {
        guard mNumberBuffers > 0 else { return 0 }

        let bytesPerFrame = streamDescription.mBytesPerFrame
        if bytesPerFrame > 0 {
            return CMItemCount(mBuffers.mDataByteSize / bytesPerFrame)
        }

        let bytesPerPacket = streamDescription.mBytesPerPacket
        let framesPerPacket = streamDescription.mFramesPerPacket
        guard bytesPerPacket > 0, framesPerPacket > 0 else { return 0 }

        return CMItemCount(
            mBuffers.mDataByteSize / bytesPerPacket * framesPerPacket
        )
    }
}
