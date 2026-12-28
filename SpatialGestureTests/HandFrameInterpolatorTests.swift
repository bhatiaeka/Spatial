import Foundation
import simd
import Testing

struct HandFrameInterpolatorTests {
    private var interpolator = HandFrameInterpolator(maximumGapSeconds: 0.1)

    @Test func hasNothingToDrawWithoutAHand() {
        #expect(interpolator.frameLandmarks(at: testStart) == nil)
    }

    @Test(arguments: [
        (secondsAfterArrival: 0.0, expectedPalmY: 0.5),
        (secondsAfterArrival: 0.02, expectedPalmY: 0.6),
        (secondsAfterArrival: 0.04, expectedPalmY: 0.7),
        (secondsAfterArrival: 1.0, expectedPalmY: 0.7)
    ])
    mutating func movesFromThePreviousFrameToTheNewestOverOneInterval(
        secondsAfterArrival: TimeInterval,
        expectedPalmY: Double
    ) throws {
        let arrival = testStart.addingTimeInterval(0.05)
        interpolator.add(makeHandFrame(at: 0, palmFraction: SIMD2(0.5, 0.5)), receivedAt: testStart)
        interpolator.add(makeHandFrame(at: 0.04, palmFraction: SIMD2(0.5, 0.7)), receivedAt: arrival)

        let landmarks = interpolator.frameLandmarks(at: arrival.addingTimeInterval(secondsAfterArrival))

        let palm = try #require(landmarks?[.middleMCP])
        #expect(abs(palm.y - expectedPalmY) < 1e-6)
    }

    @Test mutating func aFrameThatArrivesEarlyDoesNotMakeTheHandJump() throws {
        interpolator.add(makeHandFrame(at: 0, palmFraction: SIMD2(0.5, 0.4)), receivedAt: testStart)
        interpolator.add(makeHandFrame(at: 0.06, palmFraction: SIMD2(0.5, 0.6)), receivedAt: testStart.addingTimeInterval(0.06))
        let earlyArrival = testStart.addingTimeInterval(0.09)
        let drawnBefore = try #require(interpolator.frameLandmarks(at: earlyArrival)?[.middleMCP])

        interpolator.add(makeHandFrame(at: 0.09, palmFraction: SIMD2(0.5, 0.8)), receivedAt: earlyArrival)

        let drawnAfter = try #require(interpolator.frameLandmarks(at: earlyArrival)?[.middleMCP])
        #expect(abs(drawnBefore.y - 0.5) < 1e-6)
        #expect(abs(drawnAfter.y - drawnBefore.y) < 1e-6)
    }

    @Test mutating func jumpsToTheNewestFrameAfterATrackingGap() throws {
        let arrival = testStart.addingTimeInterval(0.5)
        interpolator.add(makeHandFrame(at: 0, palmFraction: SIMD2(0.5, 0.5)), receivedAt: testStart)
        interpolator.add(makeHandFrame(at: 0.5, palmFraction: SIMD2(0.5, 0.7)), receivedAt: arrival)

        #expect(try #require(interpolator.frameLandmarks(at: arrival)?[.middleMCP]).y == 0.7)
    }

    @Test mutating func clearRemovesTheHand() {
        interpolator.add(makeHandFrame(at: 0), receivedAt: testStart)
        interpolator.clear()

        #expect(interpolator.frameLandmarks(at: testStart) == nil)
    }
}
