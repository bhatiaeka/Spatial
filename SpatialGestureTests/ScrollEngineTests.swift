import Foundation
import Testing

/// Entering and leaving the scroll state. Readings arrive every 10 ms.
struct ScrollEngineTests {
    private static let scrolling = EngineState.activeContinuous(.verticalScroll)

    private let engine = GestureEngine(config: GestureConfig(), scrollInjector: ScrollRecorder())

    @Test func startsAfterThePoseIsHeldFor150Milliseconds() async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.44)
        #expect(await engine.state == .armed)

        await show(twoFingerPose, from: 0.45, to: 0.46)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func aPoseHeldWhileRaisingTheHandStillWaitsUntilArmed() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await show(twoFingerPose, from: 0, to: 0.34)
        #expect(await engine.state == .armed)

        await show(twoFingerPose, from: 0.35, to: 0.37)
        #expect(await engine.state == Self.scrolling)
    }

    @Test(arguments: [
        openHand,
        [.index: 0.8, .middle: 0.8, .ring: 0.8, .little: 0.8],
        [.index: 1.3, .middle: 0.8, .ring: 0.8, .little: 0.8],
        [.index: 1.3, .middle: 1.3, .ring: 1.3, .little: 0.8],
        [.index: 1.3, .middle: 1.3, .ring: 0.8, .little: 1.3],
        [.index: 1.3, .middle: 1.1, .ring: 0.8, .little: 0.8],
        [.index: 1.3, .middle: 1.3, .ring: 1.1, .little: 0.8],
        [.index: 1.3, .middle: 1.3, .ring: 0.8]
    ] as [FingerRatios])
    func otherAndUnclearPosesNeverStartAScroll(fingerRatios: FingerRatios) async {
        await arm()
        await show(fingerRatios, from: 0.30, to: 2)

        #expect(await engine.state == .armed)
    }

    @Test(arguments: [openHand, [.index: 1.1, .middle: 1.3, .ring: 0.8, .little: 0.8]] as [FingerRatios])
    func oneWrongOrUnclearFrameRestartsTheEntry(interruption: FingerRatios) async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.40)
        await show(interruption, from: 0.41, to: 0.41)
        await show(twoFingerPose, from: 0.42, to: 0.56)
        #expect(await engine.state == .armed)

        await show(twoFingerPose, from: 0.57, to: 0.58)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func aMissedDetectionRestartsTheEntry() async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.40)
        await loseHand(at: 0.41)
        await show(twoFingerPose, from: 0.42, to: 0.56)

        #expect(await engine.state == .armed)
    }

    @Test func aStalledCameraDoesNotCountAsHoldingThePose() async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.30)
        await show(twoFingerPose, from: 0.47, to: 0.61)
        #expect(await engine.state == .armed)

        await show(twoFingerPose, from: 0.62, to: 0.63)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func aBriefBreakInThePoseKeepsScrolling() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 0.70)
        #expect(await engine.state == Self.scrolling)

        await show(twoFingerPose, from: 0.71, to: 0.71)
        await show(openHand, from: 0.72, to: 0.81)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func breakingThePoseFor100MillisecondsReturnsToArmed() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 0.72)

        #expect(await engine.state == .armed)
    }

    @Test func unclearFingersDoNotEndAScroll() async {
        await startScrolling()
        await show([.index: 1.1, .middle: 1.1, .ring: 1.1], from: 0.61, to: 1.5)

        #expect(await engine.state == Self.scrolling)
    }

    @Test func unclearFingersDoNotRescueABrokenPose() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 0.62)
        await show([:], from: 0.63, to: 0.72)

        #expect(await engine.state == .armed)
    }

    @Test func losingTheHandKeepsScrollingBrieflyThenGoesIdle() async {
        await startScrolling()
        await loseHand(at: 0.65)
        #expect(await engine.state == Self.scrolling)

        await loseHand(at: 0.72)
        #expect(await engine.state == .idle)
    }

    @Test func aHandThatReturnsQuicklyKeepsScrolling() async {
        await startScrolling()
        await loseHand(at: 0.65)
        await show(twoFingerPose, from: 0.68, to: 0.68)

        #expect(await engine.state == Self.scrolling)
    }

    @Test func aHandThatReturnsWithAnUnclearPoseEndsTheScroll() async {
        await startScrolling()
        await loseHand(at: 0.62)
        await show([.index: 1.3, .middle: 1.3, .little: 0.8], from: 0.65, to: 0.73)

        #expect(await engine.state == .armed)
    }

    @Test func aHandThatReturnsAfterAStallEndsTheScroll() async {
        await startScrolling()
        await loseHand(at: 0.62)
        await show(twoFingerPose, from: 0.80, to: 0.80)

        #expect(await engine.state == .armed)
    }

    @Test func losingTheHandDoesNotExtendABrokenPose() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 0.68)
        await loseHand(at: 0.72)
        await show(twoFingerPose, from: 0.75, to: 0.75)

        #expect(await engine.state == .armed)
    }

    @Test func aStalledCameraDoesNotExtendABrokenPose() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 0.61)
        await show(twoFingerPose, from: 0.75, to: 0.75)

        #expect(await engine.state == .armed)
    }

    @Test func leavingTheActiveZoneEndsTheScroll() async {
        await startScrolling()
        for secondsFromStart in [0.61, 0.66, 0.72] {
            let frame = makeHandFrame(
                at: secondsFromStart,
                palmFraction: SIMD2(0.5, 0.2),
                fingerRatios: twoFingerPose
            )
            await engine.handle(.handReading(.hand(frame)))
        }

        #expect(await engine.state == .idle)
    }

    @Test func typingStopsAScrollAtOnceAndTheHandMustArmAgain() async {
        await startScrolling()
        await engine.handle(.keystroke(at: time(0.61)))
        #expect(await engine.state == .suppressedByTyping(until: time(2.11)))

        await show(twoFingerPose, from: 0.62, to: 2.2)
        #expect(await engine.state == .idle)
        await show(twoFingerPose, from: 2.21, to: 2.4)
        #expect(await engine.state == .armed)
        await show(twoFingerPose, from: 2.41, to: 2.5)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func aStalledCameraEndsAScroll() async {
        await startScrolling()
        await show(twoFingerPose, from: 2, to: 2)

        #expect(await engine.state == .idle)
    }

    @Test(.timeLimit(.minutes(1))) func announcesTheStartAndEndOfAScroll() async {
        await arm()
        var announcements = engine.states.makeAsyncIterator()
        #expect(await announcements.next() == .armed)

        await show(twoFingerPose, from: 0.30, to: 0.60)
        #expect(await announcements.next() == Self.scrolling)
        await show(openHand, from: 0.61, to: 0.72)
        #expect(await announcements.next() == .armed)
    }

    private func arm() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await show(openHand, from: 0, to: 0.29)
        #expect(await engine.state == .armed)
    }

    private func startScrolling() async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.60)
        #expect(await engine.state == Self.scrolling)
    }

    private func show(_ fingerRatios: FingerRatios, from start: TimeInterval, to end: TimeInterval) async {
        // Counting steps keeps rounding errors from dropping the last reading.
        for step in 0...Int(((end - start) * 100).rounded()) {
            let frame = makeHandFrame(at: start + Double(step) * 0.01, fingerRatios: fingerRatios)
            await engine.handle(.handReading(.hand(frame)))
        }
    }

    private func loseHand(at secondsFromStart: TimeInterval) async {
        await engine.handle(.handReading(.noHand(at: time(secondsFromStart))))
    }

    private func time(_ secondsFromStart: TimeInterval) -> Date {
        testStart.addingTimeInterval(secondsFromStart)
    }
}
