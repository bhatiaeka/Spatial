import CoreGraphics
import Foundation
import Testing

/// What the engine sends while the hand moves. The palm starts at 0.5 of the frame height.
struct ScrollMovementTests {
    private let recorder = ScrollRecorder()
    private let engine: GestureEngine

    init() {
        engine = GestureEngine(config: GestureConfig(), scrollInjector: recorder)
    }

    @Test func movingBeforeTheScrollStartsSendsNothing() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await move(openHand, from: 0, to: 0.29, palmHeights: 0.4, 0.8)
        await move(twoFingerPose, from: 0.30, to: 0.44, palmHeights: 0.8, 0.5)
        await move(twoFingerPose, from: 0.45, to: 0.60, palmHeights: 0.5, 0.5)
        #expect(await engine.state == .activeContinuous(.verticalScroll))

        #expect(recorder.totalPixels == 0)
    }

    @Test func thePageFollowsTheHand() async {
        await startScrolling()
        await move(twoFingerPose, from: 0.61, to: 0.90, palmHeights: 0.5, 0.6)
        let afterMovingUp = recorder.totalPixels
        #expect(afterMovingUp > 0)

        await move(twoFingerPose, from: 0.91, to: 1.20, palmHeights: 0.6, 0.5)
        #expect(recorder.totalPixels < afterMovingUp)
    }

    @Test func unclearFingersKeepScrolling() async {
        await startScrolling()
        await move([.index: 1.1, .middle: 1.3], from: 0.61, to: 0.90, palmHeights: 0.5, 0.6)

        #expect(recorder.totalPixels > 0)
    }

    @Test func aBrokenPoseFreezesAndAReturningOneCatchesUp() async {
        await startScrolling()
        await move(openHand, from: 0.61, to: 0.66, palmHeights: 0.5, 0.6)
        #expect(recorder.totalPixels == 0)

        await move(twoFingerPose, from: 0.67, to: 0.67, palmHeights: 0.6, 0.6)
        #expect(recorder.totalPixels > 0)
    }

    @Test func movementAfterThePoseBreaksForGoodIsNeverSent() async {
        await startScrolling()
        await move(openHand, from: 0.61, to: 0.80, palmHeights: 0.5, 0.8)
        await move(twoFingerPose, from: 0.81, to: 1.2, palmHeights: 0.8, 0.8)
        #expect(await engine.state == .activeContinuous(.verticalScroll))

        #expect(recorder.totalPixels == 0)
    }

    @Test func aBrieflyLostHandCatchesUp() async {
        await startScrolling()
        await engine.handle(.handReading(.noHand(at: time(0.63))))
        #expect(recorder.totalPixels == 0)

        await move(twoFingerPose, from: 0.66, to: 0.66, palmHeights: 0.6, 0.6)
        #expect(recorder.totalPixels > 0)
    }

    @Test(arguments: [EngineEvent.keystroke(at: testStart.addingTimeInterval(0.605)), .trackingDisabled, .interruptionBegan])
    func nothingIsSentOnceTheScrollIsStopped(event: EngineEvent) async {
        await startScrolling()
        await engine.handle(event)
        await move(twoFingerPose, from: 0.61, to: 1.0, palmHeights: 0.5, 0.8)

        #expect(recorder.totalPixels == 0)
    }

    @Test(arguments: [Int32(7), -7])
    func scrollEventsMoveThePageSmoothlyAndIgnoreHeldModifierKeys(pixels: Int32) throws {
        let event = try #require(ScrollInjector.makeEvent(movingPageUpByPixels: pixels))

        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == Int64(-pixels))
        #expect(event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0)
        #expect(event.flags == [])
    }

    private func startScrolling() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await move(openHand, from: 0, to: 0.29, palmHeights: 0.5, 0.5)
        await move(twoFingerPose, from: 0.30, to: 0.60, palmHeights: 0.5, 0.5)
        #expect(await engine.state == .activeContinuous(.verticalScroll))
    }

    /// Moves the palm evenly from the first height to the second, with a reading every 10 ms.
    private func move(
        _ fingerRatios: FingerRatios,
        from start: TimeInterval,
        to end: TimeInterval,
        palmHeights startHeight: Double,
        _ endHeight: Double
    ) async {
        let lastStep = Int(((end - start) * 100).rounded())
        for step in 0...lastStep {
            let progress = lastStep == 0 ? 1 : Double(step) / Double(lastStep)
            let palmHeight = startHeight + (endHeight - startHeight) * progress
            let frame = makeHandFrame(
                at: start + Double(step) * 0.01,
                palmFraction: SIMD2(0.5, palmHeight),
                fingerRatios: fingerRatios
            )
            await engine.handle(.handReading(.hand(frame)))
        }
    }

    private func time(_ secondsFromStart: TimeInterval) -> Date {
        testStart.addingTimeInterval(secondsFromStart)
    }
}
