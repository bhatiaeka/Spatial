import Foundation
import Testing

/// Entering and leaving the scroll state. Readings arrive every 10 ms.
struct ScrollEngineTests {
    private static let scrolling = EngineState.activeContinuous(.verticalScroll)

    private let engine = GestureEngine(config: GestureConfig(), pageScroller: ScrollRecorder(), pageZoomer: ZoomRecorder())

    @Test func startsAfterThePoseIsHeldFor150Milliseconds() async {
        await arm()
        await show(twoFingerPose, from: 0.30, to: 0.44)
        #expect(await engine.state == .armed)

        await show(twoFingerPose, from: 0.45, to: 0.46)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func aPoseHeldWhileRaisingTheHandStartsAsSoonAsItIsArmed() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await show(twoFingerPose, from: 0, to: 0.19)
        #expect(await engine.state == .idle)

        await show(twoFingerPose, from: 0.20, to: 0.21)
        #expect(await engine.state == Self.scrolling)
    }

    @Test(arguments: [
        openHand,
        fist,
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

    @Test(arguments: [twoFingerPose, [.index: 1.1, .middle: 1.3, .ring: 0.8, .little: 0.8]] as [FingerRatios])
    func briefGlimpsesOfAnotherPoseKeepScrolling(poseBetween: FingerRatios) async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 1.30)
        await show(poseBetween, from: 1.31, to: 1.31)
        await show(openHand, from: 1.32, to: 2.01)

        #expect(await engine.state == Self.scrolling)
    }

    @Test(arguments: [openHand, fist] as [FingerRatios])
    func openingOrClosingTheHandEndsTheScroll(fingerRatios: FingerRatios) async {
        await startScrolling()
        await show(fingerRatios, from: 0.61, to: 1.32)

        #expect(await engine.state == .armed)
    }

    @Test func theRingFingerAloneDoesNotEndTheScroll() async {
        await startScrolling()
        await show([.index: 1.3, .middle: 1.3, .ring: 1.3, .little: 0.8], from: 0.61, to: 1.5)

        #expect(await engine.state == Self.scrolling)
    }

    @Test func aHiddenPalmBetweenGlimpsesOfAnotherPoseKeepsScrolling() async {
        await startScrolling()
        await show(openHand, from: 0.61, to: 1.28)
        await show(openHand, from: 1.29, to: 1.29, isTippedForward: true)
        await show(openHand, from: 1.30, to: 1.97)

        #expect(await engine.state == Self.scrolling)
    }

    @Test func fingersTippedForwardKeepScrollingForTwoAndAHalfSeconds() async {
        await startScrolling()
        await show(twoFingerPose, from: 0.61, to: 3.09, isTippedForward: true)
        #expect(await engine.state == Self.scrolling)

        await show(twoFingerPose, from: 3.10, to: 3.12, isTippedForward: true)
        #expect(await engine.state != Self.scrolling)
    }

    @Test(arguments: [0.2, 0.12])
    func seeingThePoseAgainRenewsTheTime(handScale: Double) async {
        await startScrolling()
        for start in [0.61, 3.01] {
            await show(twoFingerPose, from: start, to: start + 2.38, isTippedForward: true)
            await show(twoFingerPose, from: start + 2.39, to: start + 2.39, handScale: handScale)
        }

        #expect(await engine.state == Self.scrolling)
    }

    /// The palm looks smaller, and the ratios measured then say nothing about the fingers.
    @Test func aForeshortenedHandIsNotMistakenForAFist() async {
        await startScrolling()
        await show(fist, from: 0.61, to: 2, handScale: 0.16)

        #expect(await engine.state == Self.scrolling)
    }

    @Test(arguments: [(0.76, Self.scrolling), (0.70, .armed)])
    func aMiddleFingertipCutOffByTheFrameTopStillStartsAScroll(palmHeight: Double, expected: EngineState) async {
        await arm()
        await show([.index: 1.3, .ring: 0.8, .little: 0.8], from: 0.30, to: 0.5, palmHeight: palmHeight)

        #expect(await engine.state == expected)
    }

    @Test func fingersThatStayUnclearEndTheScroll() async {
        await startScrolling()
        await show([.index: 1.1, .middle: 1.1, .ring: 1.1], from: 0.61, to: 3.12)

        #expect(await engine.state == .armed)
    }

    @Test func losingTheHandKeepsScrollingBrieflyThenGoesIdle() async {
        await startScrolling()
        await loseHand(at: 0.78)
        await loseHand(at: 0.94)
        #expect(await engine.state == Self.scrolling)

        await loseHand(at: 0.97)
        #expect(await engine.state == .idle)
    }

    @Test func aHandThatReturnsQuicklyKeepsScrolling() async {
        await startScrolling()
        await loseHand(at: 0.65)
        await show(twoFingerPose, from: 0.68, to: 0.68)

        #expect(await engine.state == Self.scrolling)
    }

    @Test func leavingTheActiveZoneEndsTheScroll() async {
        await startScrolling()
        for secondsFromStart in [0.61, 0.79, 0.97] {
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
        #expect(await engine.state == Self.scrolling)
    }

    @Test func settingTheClockBackWhileThePoseIsHeldDoesNotBlockTheScroll() async {
        await engine.handle(.trackingEnabled(at: time(100)))
        await show(twoFingerPose, from: 100, to: 100.1)
        await show(twoFingerPose, from: 40, to: 40.3)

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
        await show(openHand, from: 0.61, to: 1.32)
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

    private func show(
        _ fingerRatios: FingerRatios,
        from start: TimeInterval,
        to end: TimeInterval,
        handScale: Double = 0.2,
        palmHeight: Double = 0.6,
        isTippedForward: Bool = false
    ) async {
        // Counting steps keeps rounding errors from dropping the last reading.
        for step in 0...Int(((end - start) * 100).rounded()) {
            let frame = makeHandFrame(
                at: start + Double(step) * 0.01,
                palmFraction: SIMD2(0.5, palmHeight),
                handScale: handScale,
                fingerRatios: fingerRatios,
                isTippedForward: isTippedForward
            )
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
