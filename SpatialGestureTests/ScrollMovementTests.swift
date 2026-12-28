import Foundation
import Testing

/// What the engine asks the page to do while fingers and hands move, at 30 FPS.
struct ScrollMovementTests {
    private static let frameInterval = 1.0 / 30.0

    private let recorder = ScrollRecorder()
    private let engine: GestureEngine

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: recorder, pageZoomer: ZoomRecorder())
    }

    @Test func aDipThenAFlickUpMovesThePageUp() async {
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: -1.2, frames: 10, startingAt: time, palmRise: 0)
        #expect(recorder.totalPixels == 0)
        _ = await moveFingertip(from: -1.2, to: 1, frames: 4, startingAt: time)
        #expect(recorder.totalPixels > 0)
    }

    @Test func droppingTheFingersRepeatedlyKeepsMovingThePageDown() async {
        var time = await startScrolling()
        var previousTotal = 0.0
        for _ in 0..<4 {
            time = await dropFingers(startingAt: time)
            #expect(recorder.totalPixels < previousTotal)
            previousTotal = recorder.totalPixels
            time = await moveFingertip(from: -1.2, to: 1, frames: 9, startingAt: time)
            #expect(recorder.totalPixels == previousTotal)
        }
    }

    @Test func aSwipeCountsTheSameNearAndFar() async {
        let farRecorder = ScrollRecorder()
        let farEngine = GestureEngine(config: GestureConfig(), pageScroller: farRecorder, pageZoomer: ZoomRecorder())
        let time = await startScrolling()
        _ = await dropFingers(startingAt: time)
        let farTime = await startScrolling(farEngine, handScale: 0.15)
        _ = await dropFingers(startingAt: farTime, farEngine, handScale: 0.15)

        #expect(recorder.totalPixels < 0)
        #expect(abs(recorder.totalPixels - farRecorder.totalPixels) < 1e-6)
    }

    @Test func raisingAndLoweringTheHandInThePoseScrollsNothing() async {
        await engine.handle(.trackingEnabled(at: testStart))
        var time = 0.0
        for palmHeights in [(0.26, 0.8), (0.8, 0.8), (0.8, 0.1)] {
            for frame in 1...8 {
                let palmHeight = palmHeights.0 + (palmHeights.1 - palmHeights.0) * Double(frame) / 8
                time += Self.frameInterval
                await engine.handle(.handReading(.hand(makeHandFrame(
                    at: time,
                    palmFraction: SIMD2(0.5, palmHeight),
                    fingerRatios: twoFingerPose
                ))))
            }
        }

        #expect(recorder.totalPixels == 0)
    }

    @Test(arguments: [EngineEvent.keystroke(at: testStart.addingTimeInterval(1)), .trackingDisabled, .interruptionBegan])
    func typingPausingAndInterruptionsStopThePageAtOnce(event: EngineEvent) async {
        var time = await startScrolling()
        time = await dropFingers(startingAt: time)
        let totalBeforeStop = recorder.totalPixels
        #expect(recorder.stopCount == 0)

        await engine.handle(event)
        #expect(recorder.stopCount == 1)
        time = await dropFingers(startingAt: time)
        #expect(recorder.totalPixels == totalBeforeStop)
    }

    @Test func aHiddenIndexKnuckleDoesNotInterruptASwipe() async {
        var time = await startScrolling()
        for isIndexKnuckleHidden in [false, true] {
            let totalBeforeDrop = recorder.totalPixels
            time = await moveFingertip(
                from: 1, to: -1.2, frames: 4, startingAt: time, isIndexKnuckleHidden: isIndexKnuckleHidden
            )
            time = await moveFingertip(from: -1.2, to: 1, frames: 9, startingAt: time)
            #expect(recorder.totalPixels < totalBeforeDrop)
        }
    }

    @Test func aHiddenPalmDoesNotInterruptASwipe() async {
        var time = await startScrolling()
        var totals: [Double] = []
        for isPalmHidden in [false, false, true] {
            time = await moveFingertip(from: 1, to: -1.2, frames: 4, startingAt: time, isTippedForward: isPalmHidden)
            time = await moveFingertip(from: -1.2, to: 1, frames: 9, startingAt: time)
            totals.append(recorder.totalPixels)
        }

        #expect(totals[1] < totals[0])
        #expect(abs((totals[2] - totals[1]) - (totals[1] - totals[0])) < 1e-6)
    }

    /// The hand was partly turned away when the scroll started, so its size was only seen later.
    @Test func aHandThatFirstLooksSmallScrollsTheSame() async {
        let otherRecorder = ScrollRecorder()
        let otherEngine = GestureEngine(config: GestureConfig(), pageScroller: otherRecorder, pageZoomer: ZoomRecorder())
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: 1, frames: 5, startingAt: time)
        _ = await dropFingers(startingAt: time)
        time = await startScrolling(otherEngine, handScale: 0.15)
        time = await moveFingertip(from: 1, to: 1, frames: 5, startingAt: time, otherEngine)
        _ = await dropFingers(startingAt: time, otherEngine)

        #expect(recorder.totalPixels < 0)
        #expect(recorder.fastestGlide > 0)
        #expect(abs(recorder.fastestGlide - otherRecorder.fastestGlide) < 1e-6)
    }

    @Test func aHarderFlickGlidesMuchFaster() async {
        let gentleRecorder = ScrollRecorder()
        let gentleEngine = GestureEngine(config: GestureConfig(), pageScroller: gentleRecorder, pageZoomer: ZoomRecorder())
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: -1.2, frames: 14, startingAt: time, palmRise: 0)
        _ = await moveFingertip(from: -1.2, to: 1, frames: 4, startingAt: time)
        time = await startScrolling(gentleEngine)
        time = await moveFingertip(from: 1, to: -1.2, frames: 14, startingAt: time, gentleEngine, palmRise: 0)
        _ = await moveFingertip(from: -1.2, to: 1, frames: 8, startingAt: time, gentleEngine)

        #expect(gentleRecorder.fastestGlide > 0)
        #expect(recorder.fastestGlide > 3 * gentleRecorder.fastestGlide)
    }

    @Test func aVeryHardFlickGlidesNoFasterThanTheLimit() async {
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: -1.2, frames: 14, startingAt: time, palmRise: 0)
        _ = await moveFingertip(from: -1.2, to: 1, frames: 2, startingAt: time)

        #expect(recorder.fastestGlide == GestureConfig().scroll.maxGlidePixelsPerSecond)
    }

    @Test func repeatedQuickFlicksGlideFasterUpToALimit() async {
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: -1.2, frames: 14, startingAt: time, palmRise: 0)
        var glides: [Double] = []
        for _ in 0..<8 {
            recorder.forgetMovements()
            time = await moveFingertip(from: -1.2, to: 1, frames: 4, startingAt: time)
            glides.append(recorder.fastestGlide)
            time = await moveFingertip(from: 1, to: -1.2, frames: 5, startingAt: time)
        }

        #expect(glides[0] > 0)
        #expect(glides[1] > glides[0])
        #expect(glides[2] > glides[1])
        #expect(abs(glides[7] - glides[6]) < 1e-6)
        #expect(glides[7] > 2.4 * glides[0])
        #expect(glides[7] < 2.6 * glides[0])
    }

    /// Many people dip by bending the two fingers while the palm stays upright.
    @Test func bentFingersBetweenFlicksKeepScrolling() async {
        var time = await startScrolling()
        for _ in 0..<3 {
            time = await moveFingertip(from: 1, to: -1.2, frames: 9, startingAt: time, fingerRatios: fist)
            time = await moveFingertip(from: -1.2, to: -1.2, frames: 6, startingAt: time, fingerRatios: fist)
            #expect(await engine.state == .activeContinuous(.verticalScroll))
            let totalBeforeFlick = recorder.totalPixels
            time = await moveFingertip(from: -1.2, to: 1, frames: 4, startingAt: time)
            #expect(recorder.totalPixels > totalBeforeFlick)
        }
    }

    @Test func curlingTheHandAfterReadingOnDoesNotMoveThePage() async {
        var time = await startScrolling()
        time = await moveFingertip(from: 1, to: -1.2, frames: 9, startingAt: time, palmRise: 0)
        time = await moveFingertip(from: -1.2, to: 1, frames: 4, startingAt: time)
        let totalBeforeCurling = recorder.totalPixels
        time = await moveFingertip(from: 1, to: 0, frames: 6, startingAt: time, fingerRatios: fist)
        _ = await moveFingertip(from: 0, to: 0, frames: 18, startingAt: time, fingerRatios: fist)

        #expect(recorder.totalPixels == totalBeforeCurling)
        #expect(await engine.state == .armed)
    }

    /// Lowering the hand after a swipe is how a scroll normally ends, so the page keeps gliding.
    @Test func losingTheHandLetsThePageGlide() async {
        let time = await startScrolling()
        for frame in 1...15 {
            let lostAt = testStart.addingTimeInterval(time + Double(frame) * Self.frameInterval)
            await engine.handle(.handReading(.noHand(at: lostAt)))
        }

        #expect(await engine.state == .idle)
        #expect(recorder.stopCount == 0)
    }

    /// Returns the time of the last reading, in seconds from the start.
    private func startScrolling(_ otherEngine: GestureEngine? = nil, handScale: Double = 0.2) async -> TimeInterval {
        let engine = otherEngine ?? engine
        await engine.handle(.trackingEnabled(at: testStart))
        let time = await moveFingertip(from: 1, to: 1, frames: 10, startingAt: 0, engine, handScale: handScale)
        #expect(await engine.state == .activeContinuous(.verticalScroll))
        return time
    }

    /// Drops the fingertip, then rests long enough to tell the drop from a dip.
    private func dropFingers(
        startingAt startTime: TimeInterval,
        _ otherEngine: GestureEngine? = nil,
        handScale: Double = 0.2
    ) async -> TimeInterval {
        let dropEnd = await moveFingertip(
            from: 1, to: -1.2, frames: 4, startingAt: startTime, otherEngine, handScale: handScale, palmRise: 0.7
        )
        return await moveFingertip(
            from: -1.2, to: -1.2, frames: 3, startingAt: dropEnd, otherEngine, handScale: handScale, palmRise: 0.7
        )
    }

    /// Offsets are in hand lengths above the knuckle.
    private func moveFingertip(
        from startOffset: Double,
        to endOffset: Double,
        frames: Int,
        startingAt startTime: TimeInterval,
        _ otherEngine: GestureEngine? = nil,
        handScale: Double = 0.2,
        palmRise: Double = 1,
        fingerRatios: FingerRatios = twoFingerPose,
        isTippedForward: Bool = false,
        isIndexKnuckleHidden: Bool = false
    ) async -> TimeInterval {
        for frame in 1...frames {
            let offset = startOffset + (endOffset - startOffset) * Double(frame) / Double(frames)
            await (otherEngine ?? engine).handle(.handReading(.hand(makeHandFrame(
                at: startTime + Double(frame) * Self.frameInterval,
                handScale: handScale,
                fingerRatios: fingerRatios,
                isTippedForward: isTippedForward,
                isIndexKnuckleHidden: isIndexKnuckleHidden,
                indexTipOffset: offset,
                palmRise: palmRise
            ))))
        }
        return startTime + Double(frames) * Self.frameInterval
    }
}
