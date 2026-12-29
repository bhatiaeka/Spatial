import Foundation
import simd
import Testing

/// Two-finger strokes to the side, at 30 camera frames per second. Every test runs for both sides: 1 is the user's
/// right, -1 the left.
struct SidewaysScrollTests {
    private static let bothSides = [1.0, -1]
    private static let strokeLength = SimulatedSidewaysHand.strokeLength

    private var hand = SimulatedSidewaysHand()
    private var page: ScrollRecorder { hand.page }

    // MARK: Strokes and the way back

    /// The content goes along with the fingers, which reveals what is on the other side.
    @Test(arguments: bothSides)
    mutating func aStrokeTakesThePageAlong(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)

        #expect(page.rightwardPixels * side < 0)
        #expect(page.downwardPixels == 0)
        #expect(page.fastestGlide > 0)
    }

    @Test(arguments: [0, 8], [4, 6, 10])
    mutating func repeatedStrokesMoveThePageOneWay(framesOfRest: Int, framesBack: Int) async {
        for side in Self.bothSides {
            hand = SimulatedSidewaysHand()
            await hand.startScrolling()
            for _ in 0..<4 {
                page.forgetMovements()
                await hand.stroke(to: side)
                #expect(page.rightwardPixels * side < 0)

                page.forgetMovements()
                await hand.rest(frames: framesOfRest)
                await hand.comeBack(from: side, frames: framesBack)
                #expect(page.totalPixels == 0)
            }
        }
    }

    /// Recorded: before each swipe to the left the hand swung to the right almost as fast.
    @Test(arguments: bothSides)
    mutating func gettingReadyForAStrokeDoesNotDecideTheDirection(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: -side, frames: 6)
        for _ in 0..<4 {
            page.forgetMovements()
            await hand.stroke(to: side)
            #expect(page.rightwardPixels * side < 0)

            page.forgetMovements()
            await hand.rest(frames: 6)
            await hand.stroke(to: -side, frames: 6)
            #expect(page.totalPixels == 0)
        }
    }

    /// Recorded: a hand turned to the right hid its fingertips for 0.6 s.
    @Test(arguments: bothSides)
    mutating func strokesGoOnAfterTheFingersWereHidden(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.disappear(frames: 18)
        #expect(await hand.engine.state == .activeContinuous(.scroll))

        await hand.comeBack(from: side, frames: 10)
        page.forgetMovements()
        await hand.stroke(to: side)
        #expect(page.rightwardPixels * side < 0)
    }

    @Test(arguments: bothSides)
    mutating func aMuchFasterMoveBackChangesTheDirectionAtOnce(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side, frames: 6)
        page.forgetMovements()
        await hand.comeBack(from: side, frames: 2)

        #expect(page.rightwardPixels * side > 0)
    }

    /// Recorded: the palm sank below the zone for other gestures and stayed there for several strokes.
    @Test(arguments: bothSides)
    mutating func strokesGoOnWhileTheHandSinks(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.sink(toPalmHeight: 0.1, from: side)
        await hand.rest(atPalmHeight: 0.1, frames: 12)
        page.forgetMovements()
        for _ in 0..<4 {
            hand.tipOffset.x += Self.strokeLength * side / 4
            await hand.rest(atPalmHeight: 0.1, frames: 1)
        }

        #expect(page.rightwardPixels * side < 0)
    }

    @Test(arguments: bothSides)
    mutating func aHandThatStaysLowStopsScrolling(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.sink(toPalmHeight: 0.1, from: side)
        await hand.rest(atPalmHeight: 0.1, frames: 40)

        #expect(await hand.engine.state == .idle)
    }

    /// The hidden part must not make a slow way back look faster than the strokes.
    @Test(arguments: [(5, 4), (5, 5), (6, 3), (6, 4)])
    mutating func aSlowWayBackThatIsPartlyHiddenDoesNotStopTheStrokes(framesOut: Int, hiddenFrames: Int) async {
        for side in Self.bothSides {
            hand = SimulatedSidewaysHand()
            await hand.startScrolling()
            for _ in 0..<5 {
                page.forgetMovements()
                await hand.stroke(to: side, frames: framesOut)
                #expect(page.rightwardPixels * side < 0)

                page.forgetMovements()
                await hand.comeBack(from: side, frames: 10, hiddenFrames: hiddenFrames)
                #expect(page.totalPixels == 0)
            }
        }
    }

    /// Out there the fingers point at the camera, which hides the pose.
    @Test(arguments: bothSides)
    mutating func aMoveBackAfterARestMovesThePageBack(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.rest(frames: 45)
        page.forgetMovements()
        await hand.comeBack(from: side, frames: 4)

        #expect(page.rightwardPixels * side > 0)
    }

    @Test(arguments: bothSides)
    mutating func aFasterStrokeGlidesFaster(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side, frames: 6)
        let gentleGlide = page.fastestGlide
        await hand.comeBack(from: side, frames: 30)
        page.forgetMovements()
        await hand.stroke(to: side, frames: 4)

        #expect(gentleGlide > 0)
        #expect(page.fastestGlide > gentleGlide)
    }

    @Test(arguments: bothSides)
    mutating func aStrokeWithTheWholeHandMovesThePageToo(side: Double) async {
        await hand.startScrolling()
        for step in 1...5 {
            await hand.show(tipOffset: hand.tipOffset, palmShift: SIMD2(0.36 * side * Double(step), 0))
        }

        #expect(page.rightwardPixels * side < 0)
        #expect(page.downwardPixels == 0)
    }

    /// Recorded: the camera lost the hand for 0.3 s, and most of the stroke with it.
    @Test(arguments: bothSides)
    mutating func aStrokeStillCountsIfTheCameraLosesTheHandHalfway(side: Double) async {
        await hand.startScrolling()
        await hand.disappear(frames: 8)
        hand.tipOffset.x += 2.2 * side
        await hand.rest(frames: 1)
        await hand.moveFingertips(by: SIMD2(0.2 * side, 0), frames: 2)

        #expect(page.rightwardPixels * side < 0)
        // What was hidden counts for at most one hand length.
        #expect(abs(page.rightwardPixels) < 1.3 * GestureConfig().scroll.pixelsPerHandLength)
    }

    /// The hand is out of sight for a moment and appears further out.
    @Test(arguments: bothSides)
    mutating func aHandThatWasOutOfSightDoesNotMakeThePageJump(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        let pixelsBefore = page.rightwardPixels
        await hand.disappear(frames: 8)
        #expect(await hand.engine.state == .activeContinuous(.scroll))
        hand.tipOffset.x += 0.8 * side
        await hand.rest(frames: 1)

        #expect(page.rightwardPixels == pixelsBefore)
    }

    // MARK: Moves that are not strokes

    @Test(arguments: bothSides)
    mutating func aSlowMoveDoesNotMoveThePage(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(Self.strokeLength * side, 0), frames: 13)
        await hand.comeBack(from: side, frames: 13)

        #expect(page.totalPixels == 0)
    }

    @Test(arguments: bothSides)
    mutating func aQuickTwitchDoesNotMoveThePage(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0.6 * side, 0), frames: 2)
        await hand.rest(frames: 10)

        #expect(page.totalPixels == 0)
    }

    @Test(arguments: bothSides)
    mutating func aHandThatDropsAwayDoesNotMoveThePageSideways(side: Double) async {
        await hand.startScrolling()
        for step in 1...5 {
            hand.tipOffset.x += Self.strokeLength * side / 5
            await hand.show(tipOffset: hand.tipOffset, palmShift: SIMD2(0, -0.4 * Double(step)))
        }

        #expect(page.rightwardPixels == 0)
    }

    /// Such as when the fingers open for the pose one after the other.
    @Test(arguments: bothSides)
    mutating func theIndexFingerAloneDoesNotMoveThePage(side: Double) async {
        await hand.startScrolling()
        var middleTipOffset = hand.tipOffset
        for _ in 0..<5 {
            hand.tipOffset.x += Self.strokeLength * side / 5
            middleTipOffset += SIMD2(0.05 * side, 0.2)
            await hand.show(tipOffset: hand.tipOffset, middleTipOffset: middleTipOffset)
        }

        #expect(page.rightwardPixels == 0)
    }

    @Test(arguments: [EngineEvent.keystroke(at: testStart.addingTimeInterval(1)), .trackingDisabled, .interruptionBegan,
                      .appContextChanged(arePageGesturesPaused: true)])
    mutating func whatStopsAScrollStopsASidewaysOneToo(event: EngineEvent) async {
        await hand.startScrolling()
        await hand.stroke(to: 1)
        #expect(page.stopCount == 0)
        await hand.engine.handle(event)
        #expect(page.stopCount == 1)

        page.forgetMovements()
        await hand.comeBack(from: 1, frames: 10)
        await hand.stroke(to: 1)
        #expect(page.totalPixels == 0)
    }
}
