import Foundation
import simd
import Testing

struct SmoothingTests {
    private let frameInterval = 1.0 / 30.0
    private let parameters = GestureConfig().smoothing

    @Test func filterReducesJitterOfAStillHand() {
        var filter = OneEuroFilter(parameters: parameters, maximumGapSeconds: 0.1)
        let jitter = 0.004
        let smoothed = (0..<60).map { index in
            let offset = index.isMultiple(of: 2) ? jitter : -jitter
            return filter.smooth(SIMD2(0.5 + offset, 0.5), at: testStart.addingTimeInterval(Double(index) * frameInterval)).x
        }

        let settled = smoothed.suffix(30)
        #expect(settled.max()! - settled.min()! < jitter)
    }

    @Test func filterKeepsUpWithAFastFlick() {
        var filter = OneEuroFilter(parameters: parameters, maximumGapSeconds: 0.1)
        let frameHeightsPerSecond = 2.0
        var lag = 0.0
        for index in 0..<12 {
            let position = Double(index) * frameInterval * frameHeightsPerSecond
            let smoothed = filter.smooth(SIMD2(position, 0), at: testStart.addingTimeInterval(Double(index) * frameInterval))
            lag = position - smoothed.x
        }

        #expect(lag / frameHeightsPerSecond < frameInterval)
    }

    @Test func filterIgnoresASampleThatDoesNotAdvanceTime() {
        var filter = OneEuroFilter(parameters: parameters, maximumGapSeconds: 0.1)
        _ = filter.smooth(SIMD2(0.5, 0.5), at: testStart)

        #expect(filter.smooth(SIMD2(0.9, 0.9), at: testStart) == SIMD2(0.5, 0.5))
    }

    @Test(arguments: [
        (secondChirality: HandChirality.left, gapSeconds: 1.0 / 30.0),
        (secondChirality: HandChirality.right, gapSeconds: 0.5)
    ])
    func builderDropsSmoothingWhenTheHandSwitchesOrReturnsAfterAGap(
        secondChirality: HandChirality,
        gapSeconds: TimeInterval
    ) throws {
        var builder = HandFrameBuilder(filterParameters: parameters, maximumGapSeconds: 0.1)
        _ = builder.makeFrame(from: hand(.right, wristY: 0.2), aspectRatio: 1, capturedAt: testStart)

        let second = builder.makeFrame(
            from: hand(secondChirality, wristY: 0.5),
            aspectRatio: 1,
            capturedAt: testStart.addingTimeInterval(gapSeconds)
        )

        #expect(try #require(second).frameLandmarks[.wrist] == SIMD2(0.5, 0.5))
    }

    @Test func builderSmoothsWristMovementOfTheSameHand() throws {
        var builder = HandFrameBuilder(filterParameters: parameters, maximumGapSeconds: 0.1)
        _ = builder.makeFrame(from: hand(.right, wristY: 0.2), aspectRatio: 1, capturedAt: testStart)

        let second = builder.makeFrame(
            from: hand(.right, wristY: 0.3),
            aspectRatio: 1,
            capturedAt: testStart.addingTimeInterval(frameInterval)
        )

        let wrist = try #require(second?.frameLandmarks[.wrist])
        #expect(wrist.y > 0.2 && wrist.y < 0.3)
    }

    @Test func filterRestartsWhenTheClockIsSetBack() {
        var filter = OneEuroFilter(parameters: parameters, maximumGapSeconds: 0.1)
        _ = filter.smooth(SIMD2(0.5, 0.5), at: testStart)

        #expect(filter.smooth(SIMD2(0.9, 0.9), at: testStart.addingTimeInterval(-5)) == SIMD2(0.9, 0.9))
    }

    @Test func builderKeepsSmoothingThroughAnUnknownChirality() throws {
        var builder = HandFrameBuilder(filterParameters: parameters, maximumGapSeconds: 0.1)
        for (index, chirality) in [HandChirality.right, .unknown].enumerated() {
            let time = testStart.addingTimeInterval(Double(index) * frameInterval)
            _ = builder.makeFrame(from: hand(chirality, wristY: 0.2), aspectRatio: 1, capturedAt: time)
        }

        let third = builder.makeFrame(
            from: hand(.right, wristY: 0.3),
            aspectRatio: 1,
            capturedAt: testStart.addingTimeInterval(2 * frameInterval)
        )

        #expect(try #require(third?.frameLandmarks[.wrist]).y < 0.3)
    }

    @Test func builderKeepsSmoothingAJointThatDropsOutForOneFrame() throws {
        var builder = HandFrameBuilder(filterParameters: parameters, maximumGapSeconds: 0.1)
        for (index, indexTip) in [SIMD2(0.5, 0.5), nil].enumerated() {
            let time = testStart.addingTimeInterval(Double(index) * frameInterval)
            _ = builder.makeFrame(from: hand(.right, wristY: 0.2, indexTip: indexTip), aspectRatio: 1, capturedAt: time)
        }

        let third = builder.makeFrame(
            from: hand(.right, wristY: 0.2, indexTip: SIMD2(0.5, 0.6)),
            aspectRatio: 1,
            capturedAt: testStart.addingTimeInterval(2 * frameInterval)
        )

        #expect(try #require(third?.frameLandmarks[.indexTip]).y < 0.6)
    }

    @Test func builderReportsAnIndexFingerWithoutAPalmButNothingLess() throws {
        var builder = HandFrameBuilder(filterParameters: parameters, maximumGapSeconds: 0.1)
        var landmarks = HandLandmarks()
        landmarks[.wrist] = SIMD2(0.5, 0.5)
        landmarks[.indexTip] = SIMD2(0.5, 0.3)
        #expect(makeFrame(from: landmarks, with: &builder) == nil)

        landmarks[.indexMCP] = SIMD2(0.5, 0.6)
        let frame = try #require(makeFrame(from: landmarks, with: &builder))
        #expect(frame.handSpace == nil)
        #expect(frame.frameLandmarks.isIndexFingerVisible)
    }

    private func makeFrame(from landmarks: HandLandmarks, with builder: inout HandFrameBuilder) -> HandFrame? {
        builder.makeFrame(
            from: DetectedHand(chirality: .right, visionLandmarks: landmarks),
            aspectRatio: 1,
            capturedAt: testStart
        )
    }

    private func hand(_ chirality: HandChirality, wristY: Double, indexTip: SIMD2<Double>? = nil) -> DetectedHand {
        var landmarks = HandLandmarks()
        landmarks[.wrist] = SIMD2(0.5, wristY)
        landmarks[.middleMCP] = SIMD2(0.5, wristY + 0.2)
        landmarks[.indexTip] = indexTip
        return DetectedHand(chirality: chirality, visionLandmarks: landmarks)
    }
}
