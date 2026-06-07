//
//  iHeardTests.swift
//  iHeardTests
//
//  Created by 周陆延 on 2026/5/8.
//

import Foundation
import Testing

@testable import iHeard

struct iHeardTests {

    @Test func estimatedElapsedTimeUsesTimestampOffset() {
        let timestamp = Date(timeIntervalSince1970: 1_000)
        let info = NowPlayingInfo(
            bundleIdentifier: nil,
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            elapsedTime: 2,
            isPlaying: true,
            contentItemIdentifier: nil,
            uniqueIdentifier: nil,
            timestamp: timestamp
        )

        let estimatedElapsed = info.estimatedElapsedTime(at: timestamp.addingTimeInterval(2.5))
        #expect(estimatedElapsed != nil)
        #expect(abs((estimatedElapsed ?? 0) - 4.5) < 0.0001)
    }

    @Test func freshTrackCheckUsesEstimatedCurrentElapsed() {
        let timestamp = Date(timeIntervalSince1970: 2_000)
        let info = NowPlayingInfo(
            bundleIdentifier: nil,
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            elapsedTime: 2,
            isPlaying: true,
            contentItemIdentifier: nil,
            uniqueIdentifier: nil,
            timestamp: timestamp
        )

        #expect(!TrackRetentionPolicy.isFreshTrack(info, at: timestamp.addingTimeInterval(2)))
    }

    @Test func retentionAllowsNaturalEndAfterLateStart() {
        let decision = TrackRetentionPolicy.evaluate(
            expectedDuration: 180,
            recordedDuration: 174.5,
            startPlaybackPosition: 3.5,
            finalPlaybackPosition: nil,
            wasPaused: false
        )

        #expect(decision.endedNaturally)
        #expect(decision.shouldSave)
    }

    @Test func retentionUsesFinalPlaybackPositionNearTrackEnd() {
        let decision = TrackRetentionPolicy.evaluate(
            expectedDuration: 180,
            recordedDuration: 170,
            startPlaybackPosition: 0,
            finalPlaybackPosition: 179.2,
            wasPaused: false
        )

        #expect(decision.endedNaturally)
        #expect(decision.shouldSave)
    }

    @Test func retentionIgnoresPauseWhenNearExpectedEnd() {
        let decision = TrackRetentionPolicy.evaluate(
            expectedDuration: 180,
            recordedDuration: 178,
            startPlaybackPosition: 0,
            finalPlaybackPosition: 179.5,
            wasPaused: true
        )

        #expect(decision.endedNaturally)
        #expect(decision.shouldSave)
    }

    @Test func retentionStillDiscardsWhenPausedFarFromEnd() {
        let decision = TrackRetentionPolicy.evaluate(
            expectedDuration: 180,
            recordedDuration: 100,
            startPlaybackPosition: 0,
            finalPlaybackPosition: 100,
            wasPaused: true
        )

        #expect(!decision.endedNaturally)
        #expect(!decision.shouldSave)
    }

}
