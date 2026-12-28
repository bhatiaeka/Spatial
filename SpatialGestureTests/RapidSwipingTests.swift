import Testing

/// Swiping back and forth without a rest.
struct RapidSwipingTests {
    private var finger = SimulatedFinger()

    /// Recorded: fingers that swing back and forth often come back faster than they swiped.
    @Test mutating func rapidSwipingKeepsTheDirection() {
        finger.startReadingOnRapidly()
        for _ in 0..<4 {
            #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 3) == 0)
            #expect(finger.swing(by: SimulatedFinger.swipeLength, frames: 6) > 0)
        }
    }

    @Test mutating func oneQuickMoveIsNotRapidSwipingYet() {
        _ = finger.dip()
        _ = finger.flick()

        #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 2) < 0)
    }

    /// Too quick to measure its speed.
    @Test mutating func aFlickWithinOneFrameStillCounts() {
        finger.startReadingOnRapidly()
        _ = finger.swing(by: -SimulatedFinger.swipeLength, frames: 4)

        #expect(finger.swing(by: SimulatedFinger.swipeLength, frames: 1) > 0)
    }

    @Test mutating func aFlickCountsFromTheFrameThatShowsTheTurn() {
        finger.startReadingOnRapidly()
        _ = finger.swing(by: -SimulatedFinger.swipeLength, frames: 4)
        #expect(finger.swing(by: 0.1, frames: 1) == 0)
        #expect(finger.swing(by: 0.8, frames: 1) > 0.8)
    }

    @Test mutating func aBlurredMoveDoesNotEndRapidSwiping() {
        finger.startReadingOnRapidly()
        #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 1) == 0)
        for _ in 0..<2 {
            #expect(finger.swing(by: SimulatedFinger.swipeLength, frames: 6) > 0)
            #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 3) == 0)
        }
    }

    @Test(arguments: [0, 0.2])
    mutating func aRestEndsRapidSwipingEvenIfTheFingerTwitches(twitch: Double) {
        finger.startReadingOnRapidly()
        _ = finger.move(by: -twitch, frames: 1, restFrames: 8)
        _ = finger.move(by: twitch, frames: 1, restFrames: 0)

        #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 2) < 0)
    }

    @Test mutating func swipesThatFollowEachOtherQuicklyFormASeries() {
        finger.startReadingOnRapidly()
        let swipesBefore = finger.earlierSwipesInSeries
        _ = finger.swing(by: -SimulatedFinger.swipeLength, frames: 4)
        _ = finger.swing(by: SimulatedFinger.swipeLength, frames: 4)
        #expect(finger.earlierSwipesInSeries == swipesBefore + 1)

        _ = finger.move(by: 0, frames: 15)
        _ = finger.dip()
        _ = finger.flick()
        #expect(finger.earlierSwipesInSeries == 0)
    }

    @Test mutating func aSwipeTheOtherWayStartsANewSeries() {
        finger.startReadingOnRapidly()
        #expect(finger.earlierSwipesInSeries > 0)
        _ = finger.move(by: 0, frames: 6)

        #expect(finger.swing(by: -SimulatedFinger.swipeLength, frames: 2) < 0)
        #expect(finger.earlierSwipesInSeries == 0)
    }
}
