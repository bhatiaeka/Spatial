import Foundation
import simd
import Testing

/// Two-finger strokes to the side together with scrolling up and down and with zooming, at 30 camera frames per second.
/// Sides are 1 for the user's right and -1 for the left.
struct SidewaysInterplayTests {
    private static let bothSides = [1.0, -1]
    private static let strokeLength = SimulatedSidewaysHand.strokeLength

    private var hand = SimulatedSidewaysHand()
    private var page: ScrollRecorder { hand.page }

    /// The fingers often sink or rise on their way back, fast enough for a swipe.
    @Test(arguments: bothSides, [1.4, -1.4])
    mutating func aSlantedWayBackDoesNotScrollUpOrDown(side: Double, rise: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.4), frames: 9)
        await hand.stroke(to: side)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(-Self.strokeLength * side, rise), frames: 4)

        #expect(page.downwardPixels == 0)
    }

    @Test(arguments: bothSides)
    mutating func aFlickUpSoonAfterAStrokeStillScrolls(side: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.comeBack(from: side, frames: 8)
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)

        #expect(page.downwardPixels > 0)
        #expect(page.rightwardPixels == 0)
    }

    @Test(arguments: bothSides)
    mutating func aStrokeRightAfterAFlickUpMovesThePageSideways(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)
        await hand.rest(frames: 8)
        page.forgetMovements()
        await hand.stroke(to: side)

        #expect(page.rightwardPixels * side < 0)
        #expect(page.downwardPixels == 0)
    }

    @Test(arguments: bothSides, [1.8, -1.8])
    mutating func aDiagonalStrokeDoesNotMoveThePageSideways(side: Double, rise: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(Self.strokeLength * side, rise), frames: 5)

        #expect(page.rightwardPixels == 0)
    }

    /// Not even once the rise is so long ago that the rest of the move looks sideways.
    @Test(arguments: bothSides, [1.8, -1.8])
    mutating func aSlantedFlickThatSettlesToTheSideDoesNotMoveThePageSideways(side: Double, rise: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(1.3 * side, rise), frames: 4)
        await hand.moveFingertips(by: SIMD2(0.6 * side, 0), frames: 15)

        #expect(page.rightwardPixels == 0)
    }

    /// Fingers that drop often swing to the side where they turn.
    @Test(arguments: bothSides)
    mutating func swingingToTheSideAfterADropDoesNotMoveThePageSideways(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.8), frames: 4)
        await hand.moveFingertips(by: SIMD2(1.2 * side, 0), frames: 3)

        #expect(page.rightwardPixels == 0)
    }

    /// It would also stop the page from gliding on to the side.
    @Test(arguments: bothSides)
    mutating func aTremblingHandDoesNotScrollUpOrDownAfterAStroke(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)
        await hand.rest(frames: 30)
        await hand.stroke(to: side)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0, 0.04), frames: 20)

        #expect(page.totalPixels == 0)
    }

    /// That would cut the glide to the side short.
    @Test(arguments: bothSides)
    mutating func aStrokeThatEndsSlowlyWhileRisingDoesNotScrollUp(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)
        await hand.rest(frames: 8)
        await hand.stroke(to: side)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0.4 * side, 0.5), frames: 10)

        #expect(page.downwardPixels == 0)
        #expect(page.rightwardPixels * side < 0)
    }

    /// Without a rest, the first frames of the flick can still be the end of the stroke, but the last one scrolls.
    @Test(arguments: bothSides, [0, 1, 3])
    mutating func aSlantedFlickUpRightAfterAStrokeScrolls(side: Double, framesOfRest: Int) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.rest(frames: framesOfRest)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0.2 * side, 1.8), frames: 4)

        #expect(page.downwardPixels > 40)
        #expect(abs(page.rightwardPixels) < 20)
    }

    @Test(arguments: bothSides, [0, 1, 3])
    mutating func aSlantedDropRightAfterAStrokeScrollsBack(side: Double, framesOfRest: Int) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.8), frames: 4)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 14)
        await hand.stroke(to: side)
        await hand.rest(frames: framesOfRest)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0.2 * side, -1.8), frames: 4)

        #expect(page.downwardPixels < -40)
        #expect(abs(page.rightwardPixels) < 20)
    }

    /// The last bit of drift would stop the page.
    @Test(arguments: bothSides, [0, 1])
    mutating func aSlantedFlickUpThatSlowsDownKeepsItsGlide(side: Double, framesOfRest: Int) async {
        await hand.startScrolling()
        await hand.stroke(to: side)
        await hand.rest(frames: framesOfRest)
        await hand.flick(by: SIMD2(0.4 * side, 2.4), frames: 8)

        #expect(page.latestAxis == .vertical)
    }

    @Test(arguments: bothSides)
    mutating func aStrokeGoesOnWhileTheWholeHandRises(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)
        await hand.rest(frames: 8)
        await hand.stroke(to: side)
        for frame in 1...6 {
            if frame == 5 { page.forgetMovements() }
            hand.tipOffset.x += 0.1 * side
            await hand.show(tipOffset: hand.tipOffset, palmShift: SIMD2(0, 0.25 * Double(frame)))
        }

        #expect(page.rightwardPixels * side < 0)
        #expect(page.downwardPixels == 0)
    }

    @Test(arguments: bothSides)
    mutating func aStrokeThatEndsInACurveDownGoesOnScrolling(side: Double) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(1.35 * side, 0), frames: 3)
        await hand.moveFingertips(by: SIMD2(0.45 * side, -0.6), frames: 3)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0.45 * side, -0.6), frames: 3)

        #expect(page.rightwardPixels * side < -40)
        #expect(page.downwardPixels == 0)
    }

    /// The fingers go on rising after the flick, but further to the side than up.
    @Test(arguments: bothSides, [(3, false), (36, true)])
    mutating func aSlantedRiseScrollsOnlyWellAfterAStroke(side: Double, rest: (frames: Int, scrolls: Bool)) async {
        await hand.startScrolling()
        await hand.moveFingertips(by: SIMD2(0, -1.4), frames: 9)
        await hand.moveFingertips(by: SIMD2(0, 1.8), frames: 4)
        await hand.rest(frames: 8)
        await hand.stroke(to: side)
        await hand.rest(frames: rest.frames)
        page.forgetMovements()
        await hand.moveFingertips(by: SIMD2(0.6 * side, 0.5), frames: 12)

        #expect((page.downwardPixels > 0) == rest.scrolls)
    }

    /// Down there a loose fist, which looks like touching fingertips, is only a hand on its way down.
    @Test(arguments: [0.05, 0.2])
    mutating func aHandThatSankBetweenStrokesDoesNotStartAZoom(palmHeight: Double) async {
        await hand.startScrolling()
        await hand.stroke(to: 1)
        await hand.sink(toPalmHeight: palmHeight, from: 1)
        await hand.touchFingertips(atPalmHeight: palmHeight, frames: 6)

        #expect(await hand.engine.state == .activeContinuous(.scroll))
        #expect(page.stopCount == 0)
    }
}
