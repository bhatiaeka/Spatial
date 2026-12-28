import Foundation
import simd
import Testing

struct GestureEngineTests {
    private let engine = GestureEngine(config: GestureConfig(), pageScroller: ScrollRecorder(), pageZoomer: ZoomRecorder())

    @Test func startsPausedAndIgnoresHandsUntilEnabled() async {
        await showHand(from: 0, to: 1)
        #expect(await engine.state == .pausedByUser)

        await engine.handle(.trackingEnabled(at: time(0)))
        #expect(await engine.state == .idle)
    }

    @Test func armsOnlyAfterTheDwell() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await showHand(from: 0, to: 0.18)
        #expect(await engine.state == .idle)

        await showHand(from: 0.2, to: 0.22)
        #expect(await engine.state == .armed)
    }

    @Test func aBreakInTheDwellRestartsIt() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await showHand(from: 0, to: 0.15)
        await loseHand(at: 0.16)
        await showHand(from: 0.18, to: 0.3)

        #expect(await engine.state == .idle)
    }

    @Test(arguments: [
        makeHandFrame(at: 0, handScale: 0.13),
        makeHandFrame(at: 0, palmFraction: SIMD2(0.10, 0.6)),
        makeHandFrame(at: 0, palmFraction: SIMD2(0.90, 0.6)),
        makeHandFrame(at: 0, palmFraction: SIMD2(0.5, 0.2))
    ])
    func staysIdleForAHandTooFarAwayOrOutsideTheZone(template: HandFrame) async {
        await engine.handle(.trackingEnabled(at: time(0)))
        for step in 0..<20 {
            await engine.handle(.handReading(.hand(HandFrame(
                capturedAt: testStart.addingTimeInterval(Double(step) * 0.033),
                aspectRatio: template.aspectRatio,
                frameLandmarks: template.frameLandmarks,
                handSpace: template.handSpace
            ))))
        }

        #expect(await engine.state == .idle)
    }

    @Test func armedSurvivesABriefLossButNotALongOne() async {
        await arm()
        await loseHand(at: 0.35)
        #expect(await engine.state == .armed)

        await loseHand(at: 0.45)
        #expect(await engine.state == .idle)
    }

    @Test func typingSuppressesAHandForOneAndAHalfSecondsAfterTheLastKey() async {
        await arm()
        await engine.handle(.keystroke(at: time(0.4)))
        await engine.handle(.keystroke(at: time(1.0)))
        await showHand(from: 1.0, to: 2.48)
        #expect(await engine.state == .suppressedByTyping(until: time(2.5)))

        await showHand(from: 2.5, to: 2.6)
        #expect(await engine.state == .idle)

        await showHand(from: 2.62, to: 2.8)
        #expect(await engine.state == .armed)
    }

    @Test func pausingOrAnInterruptionDoesNotCutTypingSuppressionShort() async {
        await arm()
        await engine.handle(.keystroke(at: time(0.4)))
        await engine.handle(.interruptionBegan)
        await engine.handle(.interruptionEnded(at: time(0.6)))
        #expect(await engine.state == .suppressedByTyping(until: time(1.9)))

        await engine.handle(.trackingDisabled)
        await engine.handle(.keystroke(at: time(0.8)))
        await engine.handle(.trackingEnabled(at: time(1)))
        #expect(await engine.state == .suppressedByTyping(until: time(2.3)))
    }

    @Test func aFrameCapturedJustBeforeAKeystrokeDoesNotCancelSuppression() async {
        await arm()
        await engine.handle(.keystroke(at: time(0.41)))
        await showHand(from: 0.40, to: 0.9)

        #expect(await engine.state == .suppressedByTyping(until: time(1.91)))
    }

    @Test func expiredTypingSuppressionIsNotResumed() async {
        await engine.handle(.keystroke(at: time(0)))
        await engine.handle(.trackingEnabled(at: time(5)))

        #expect(await engine.state == .idle)
    }

    @Test func aStalledCameraDoesNotCountAsAHandHeldStill() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await showHand(from: 0, to: 0)
        await showHand(from: 5, to: 5)
        #expect(await engine.state == .idle)

        await showHand(from: 5.02, to: 5.3)
        #expect(await engine.state == .armed)
        await showHand(from: 9, to: 9)
        #expect(await engine.state == .idle)
    }

    @Test func settingTheClockBackDoesNotFreezeTheEngine() async {
        await engine.handle(.trackingEnabled(at: time(100)))
        await showHand(from: 100, to: 100.3)
        await engine.handle(.keystroke(at: time(100.4)))
        await showHand(from: 40, to: 40.3)

        #expect(await engine.state == .armed)
    }

    /// A slow computer can handle a frame long after it was captured.
    @Test func aLateFrameDoesNotEndTheTypingSuppression() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await engine.handle(.keystroke(at: time(1)))
        await showHand(from: 0.5, to: 0.5)

        #expect(await engine.state == .suppressedByTyping(until: time(2.5)))
    }

    @Test func theMiddleKnuckleDecidesWhetherTheHandIsInTheZone() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        for step in 0..<15 {
            let frame = makeHandFrame(at: Double(step) * 0.02, palmFraction: SIMD2(0.5, 0.3), handScale: 0.2)
            await engine.handle(.handReading(.hand(frame)))
        }

        #expect(await engine.state == .armed)
    }

    @Test func pausingStopsAnArmedEngine() async {
        await arm()
        await engine.handle(.trackingDisabled)

        #expect(await engine.state == .pausedByUser)
    }

    @Test(.timeLimit(.minutes(1))) func announcesEveryStateChange() async {
        var announcements = engine.states.makeAsyncIterator()

        await engine.handle(.trackingEnabled(at: time(0)))
        #expect(await announcements.next() == .idle)
        await engine.handle(.keystroke(at: time(1)))
        #expect(await announcements.next() == .suppressedByTyping(until: time(2.5)))
        await engine.handle(.interruptionBegan)
        #expect(await announcements.next() == .interrupted)
        await engine.handle(.trackingDisabled)
        #expect(await announcements.next() == .pausedByUser)
    }

    @Test func keystrokesDoNotWakeAPausedEngine() async {
        await engine.handle(.keystroke(at: time(0)))
        #expect(await engine.state == .pausedByUser)
    }

    @Test func interruptionStopsTrackingAndResumesIdle() async {
        await arm()
        await engine.handle(.interruptionBegan)
        await showHand(from: 0.4, to: 1)
        #expect(await engine.state == .interrupted)

        await engine.handle(.interruptionEnded(at: time(1)))
        #expect(await engine.state == .idle)
    }

    @Test func userPauseOutlastsAnInterruption() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await engine.handle(.interruptionBegan)
        await engine.handle(.trackingDisabled)
        await engine.handle(.interruptionEnded(at: time(1)))

        #expect(await engine.state == .pausedByUser)
    }

    @Test func enablingDuringAnInterruptionWaitsForItToEnd() async {
        await engine.handle(.interruptionBegan)
        await engine.handle(.trackingEnabled(at: time(0)))
        #expect(await engine.state == .interrupted)

        await engine.handle(.interruptionEnded(at: time(1)))
        #expect(await engine.state == .idle)
    }

    private func arm() async {
        await engine.handle(.trackingEnabled(at: time(0)))
        await showHand(from: 0, to: 0.3)
        #expect(await engine.state == .armed)
    }

    private func showHand(from start: TimeInterval, to end: TimeInterval) async {
        for secondsFromStart in stride(from: start, through: end, by: 0.02) {
            await engine.handle(.handReading(.hand(makeHandFrame(at: secondsFromStart))))
        }
    }

    private func loseHand(at secondsFromStart: TimeInterval) async {
        await engine.handle(.handReading(.noHand(at: time(secondsFromStart))))
    }

    private func time(_ secondsFromStart: TimeInterval) -> Date {
        testStart.addingTimeInterval(secondsFromStart)
    }
}
