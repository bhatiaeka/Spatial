import CoreGraphics
import Foundation
import Testing

/// Camera frames arrive 30 times a second, screen refreshes 60 or 120 times.
/// Only whole pixels are sent, so rounding can leave the last one for the next swipe.
struct ScrollMotionTests {
    private var motion = ScrollMotion(config: GestureConfig())

    @Test mutating func aSlowMoveScrollsExactlyAsFarAsTheFinger() {
        var scrolled: Int32 = 0
        for _ in 0..<60 {
            motion.follow(PageMovement(pixels: 1.5, glidePixelsPerSecond: 20))
            scrolled += refresh(times: 4).reduce(0, +)
        }
        scrolled += refresh(times: 60).reduce(0, +)

        #expect((89...91).contains(scrolled))
        #expect(motion.isAtRest)
    }

    @Test mutating func aSteadyMoveIsSpreadEvenlyOverTheRefreshes() {
        for _ in 0..<10 {
            motion.follow(PageMovement(pixels: 40, glidePixelsPerSecond: 1200))
            _ = refresh(times: 4)
        }
        motion.follow(PageMovement(pixels: 40, glidePixelsPerSecond: 1200))

        for pixels in refresh(times: 4) {
            #expect((8...13).contains(pixels))
        }
    }

    /// The first part of a swipe arrives in one step, once it is certain that it is a swipe.
    @Test(arguments: [17.0, 110])
    mutating func theSizeOfTheFirstStepDoesNotMakeThePageGlide(pixels: Double) {
        motion.follow(PageMovement(pixels: pixels))

        #expect((Int32(pixels) - 1...Int32(pixels)).contains(refresh(times: 60).reduce(0, +)))
        #expect(motion.isAtRest)
    }

    @Test mutating func aFasterSwipeOfTheSameLengthGoesFurther() {
        let gentle = flick(pixels: 150, glidePixelsPerSecond: 300).reduce(0, +)
        let hard = flick(pixels: 150, glidePixelsPerSecond: 3000).reduce(0, +)

        #expect(hard > 3 * gentle)
    }

    /// The finger slows down at the end of a swipe, which must not take the speed out of the glide.
    @Test mutating func aSwipeThatSlowsDownKeepsItsGlide() {
        motion.follow(PageMovement(pixels: 10, glidePixelsPerSecond: 3000))
        motion.follow(PageMovement(pixels: 10, glidePixelsPerSecond: 100))

        #expect(refresh(times: 240).reduce(0, +) > 500)
    }

    @Test mutating func theGlideDoesNotWaitForThePageToCatchUp() {
        motion.follow(PageMovement(pixels: 10, glidePixelsPerSecond: 3000))

        #expect(refresh(times: 1)[0] > 20)
    }

    @Test mutating func aFastSwipeGlidesOnAndComesToRest() {
        let steps = flick(pixels: 300, glidePixelsPerSecond: 2500)

        #expect(steps.reduce(0, +) > 450)
        #expect(steps.allSatisfy { $0 >= 0 })
        #expect(steps.suffix(60).allSatisfy { $0 == 0 })
        #expect(motion.isAtRest)
    }

    @Test mutating func aSwipeDownMirrorsASwipeUp() {
        var mirrored = self
        #expect(mirrored.flick(pixels: -300, glidePixelsPerSecond: 2500) == flick(pixels: 300, glidePixelsPerSecond: 2500).map { -$0 })
    }

    @Test mutating func theDistanceDoesNotDependOnTheRefreshRate() {
        let at120 = flick(pixels: 300, glidePixelsPerSecond: 2500).reduce(0, +)
        let at60 = flick(pixels: 300, glidePixelsPerSecond: 2500, refreshesPerSecond: 60).reduce(0, +)

        #expect(abs(at120 - at60) <= at120 / 10)
    }

    @Test mutating func stoppingEndsAGlideAtOnce() {
        motion.follow(PageMovement(pixels: 300, glidePixelsPerSecond: 2500))
        _ = refresh(times: 10)
        motion.stop()

        #expect(motion.isAtRest)
        #expect(refresh(times: 60).allSatisfy { $0 == 0 })
    }

    @Test mutating func aSwipeTheOtherWayDoesNotFightTheOldGlide() {
        motion.follow(PageMovement(pixels: 300, glidePixelsPerSecond: 2500))
        _ = refresh(times: 20)
        motion.follow(PageMovement(pixels: -100, glidePixelsPerSecond: 500))

        #expect(refresh(times: 60).allSatisfy { $0 <= 0 })
    }

    @Test(arguments: [Int32(7), -7])
    func scrollEventsArePixelPreciseAndIgnoreHeldModifierKeys(pixels: Int32) throws {
        let down = try #require(ScrollInjector.makeEvent(.vertical, scrollingByPixels: pixels))
        let right = try #require(ScrollInjector.makeEvent(.horizontal, scrollingByPixels: pixels))

        #expect(down.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == Int64(-pixels))
        #expect(down.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 0)
        #expect(right.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 0)
        #expect(right.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == Int64(-pixels))
        for event in [down, right] {
            #expect(event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0)
            #expect(event.flags == [])
        }
    }

    /// Safari and Chrome go back or forward only for sideways scrolls with a phase.
    @Test func aSidewaysScrollCannotChangeThePage() throws {
        let event = try #require(ScrollInjector.makeEvent(.horizontal, scrollingByPixels: 40))

        #expect(event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0)
        #expect(event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0)
    }

    @Test(arguments: [(ScrollAxis.vertical, ScrollAxis.horizontal), (.horizontal, .vertical)])
    mutating func aSwipeAlongTheOtherAxisStopsTheOldGlide(first: ScrollAxis, second: ScrollAxis) {
        motion.follow(PageMovement(axis: first, pixels: 300, glidePixelsPerSecond: 2500))
        _ = refresh(times: 10)
        #expect(motion.axis == first)
        motion.follow(PageMovement(axis: second, pixels: 20))

        #expect(motion.axis == second)
        #expect((19...20).contains(refresh(times: 60).reduce(0, +)))
        #expect(motion.isAtRest)
    }

    /// A quick swipe over four camera frames, then two seconds without movement.
    private mutating func flick(
        pixels: Double,
        glidePixelsPerSecond: Double,
        refreshesPerSecond: Int = 120
    ) -> [Int32] {
        var steps: [Int32] = []
        for _ in 0..<4 {
            motion.follow(PageMovement(pixels: pixels / 4, glidePixelsPerSecond: glidePixelsPerSecond))
            steps += refresh(times: refreshesPerSecond / 30, refreshesPerSecond: refreshesPerSecond)
        }
        return steps + refresh(times: refreshesPerSecond * 2, refreshesPerSecond: refreshesPerSecond)
    }

    private mutating func refresh(times: Int, refreshesPerSecond: Int = 120) -> [Int32] {
        (0..<times).map { _ in motion.advance(bySeconds: 1 / Double(refreshesPerSecond)) }
    }
}
