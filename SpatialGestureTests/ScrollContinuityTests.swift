import Foundation
import simd
import Testing

/// Camera glitches during a scroll, from raw Vision detections at 30 FPS through smoothing to the
/// pixels sent.
struct ScrollContinuityTests {
    private static let frameInterval = 1.0 / 30.0

    private struct Detection {
        var wrist = SIMD2(0.9, 0.3)
        var chirality = HandChirality.right
        /// Moves the wrist joint alone, as a bad detection does.
        var wristError = SIMD2<Double>.zero
    }

    /// Wrist offset of the bad frame, and whether the whole hand moves with it.
    @Test(arguments: [
        (SIMD2(0, 0.4), true), (SIMD2(0, 0.3), true), (SIMD2(0.5, 0.1), true), (SIMD2(0, -0.29), false)
    ])
    func oneBadFrameDoesNotMoveThePage(offset: SIMD2<Double>, isWholeHand: Bool) async {
        var badFrame = Detection()
        if isWholeHand {
            badFrame.wrist += offset
        } else {
            badFrame.wristError = offset
        }

        #expect(await pixelsSent(for: still(5) + [badFrame] + still(15)) == 0)
    }

    @Test(arguments: [HandChirality.right, .left, .unknown])
    func switchingHandsDoesNotMoveThePage(firstLabel: HandChirality) async {
        for otherWrist in [SIMD2(0.9, 0.6), SIMD2(1.2, 0.5)] {
            let otherHand = [Detection(wrist: otherWrist, chirality: firstLabel)]
                + Array(repeating: Detection(wrist: otherWrist, chirality: .left), count: 15)

            #expect(await pixelsSent(for: still(5) + otherHand) == 0)
        }
    }

    @Test func wrongLeftAndRightLabelsDoNotInterruptAScroll() async {
        let steady = upwardMovement(speed: 0.5)
        var mislabelled = steady
        for index in mislabelled.indices where index.isMultiple(of: 2) {
            mislabelled[index].chirality = .left
        }

        let steadyPixels = await pixelsSent(for: steady)
        #expect(steadyPixels > 1000)
        #expect(abs(await pixelsSent(for: mislabelled) - steadyPixels) <= 5)
    }

    @Test(arguments: [2.0, 3.0, 4.0], [1, 2])
    func aFastFlickKeepsItsLengthWhenFramesAreLost(speed: Double, lostFrames: Int) async {
        let flick = upwardMovement(speed: speed)
        var interrupted: [Detection?] = flick
        // The first three frames are still, so this loses frames in the middle of the movement.
        for index in 4..<(4 + lostFrames) { interrupted[index] = nil }

        let cleanPixels = await pixelsSent(for: flick)
        #expect(cleanPixels > 1000)
        #expect(abs(await pixelsSent(for: interrupted) - cleanPixels) <= 5)
    }

    private func still(_ frames: Int) -> [Detection] {
        Array(repeating: Detection(), count: frames)
    }

    /// Up by 0.4 frame heights, with the hand still before and after.
    private func upwardMovement(speed: Double) -> [Detection] {
        let start = Detection().wrist
        let movingFrames = Int((0.4 / (speed * Self.frameInterval)).rounded(.up))
        let moving = (1...movingFrames).map { frame in
            Detection(wrist: start + SIMD2(0, min(0.4, Double(frame) * speed * Self.frameInterval)))
        }
        return still(3) + moving + Array(repeating: Detection(wrist: start + SIMD2(0, 0.4)), count: 30)
    }

    /// Starts a scroll with a still hand, then plays the detections. `nil` is a frame without a hand.
    private func pixelsSent(for detections: [Detection?]) async -> Int32 {
        let config = GestureConfig()
        let recorder = ScrollRecorder()
        let engine = GestureEngine(config: config, scrollInjector: recorder)
        var builder = HandFrameBuilder(
            filterParameters: config.smoothing,
            maximumGapSeconds: config.maxReadingGapSeconds,
            maxWristSpeed: config.maxWristSpeed
        )
        await engine.handle(.trackingEnabled(at: testStart))
        for (index, detection) in (still(15) + detections).enumerated() {
            if index == 15 {
                #expect(await engine.state == .activeContinuous(.verticalScroll))
            }
            let time = testStart.addingTimeInterval(Double(index) * Self.frameInterval)
            let frame = detection.flatMap {
                builder.makeFrame(from: visionHand($0), aspectRatio: testAspectRatio, capturedAt: time)
            }
            await engine.handle(.handReading(frame.map(HandReading.hand) ?? .noHand(at: time)))
        }
        return recorder.totalPixels
    }

    private func visionHand(_ detection: Detection) -> DetectedHand {
        let handScale = 0.2
        var landmarks = makeFingerLandmarks(twoFingerPose).mapPositions { $0 * handScale + detection.wrist }
        landmarks[.middleMCP] = detection.wrist + SIMD2(0, handScale)
        landmarks[.wrist] = detection.wrist + detection.wristError
        return DetectedHand(
            chirality: detection.chirality,
            visionLandmarks: landmarks.mapPositions { SIMD2(1 - $0.x / testAspectRatio, $0.y) }
        )
    }
}
