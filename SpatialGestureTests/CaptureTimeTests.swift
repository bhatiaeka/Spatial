import CoreMedia
import Foundation
import Testing

struct CaptureTimeTests {
    @Test func aFrameCountsFromWhenItWasTakenNotDelivered() throws {
        let takenAt = CMClockGetHostTimeClock().time - CMTime(seconds: 0.08, preferredTimescale: 1_000_000)
        let timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: takenAt, decodeTimeStamp: .invalid)
        let sampleBuffer = try CMSampleBuffer(
            dataBuffer: nil,
            formatDescription: nil,
            numSamples: 1,
            sampleTimings: [timing],
            sampleSizes: []
        )

        let ageSeconds = Date.now.timeIntervalSince(CameraFrameProcessor.captureTime(of: sampleBuffer))

        #expect((0.079...0.5).contains(ageSeconds))
    }

    @Test func pointingCountsOnTheHostClock() {
        let clock = CMClockGetHostTimeClock()
        let takenAt = clock.time

        #expect(HostClock.seconds(ofPictureAt: takenAt, on: clock) == takenAt.seconds)
        #expect(HostClock.seconds(ofPictureAt: takenAt, on: nil) == takenAt.seconds)
        #expect((0...0.5).contains(HostClock.now - takenAt.seconds))
    }
}
