import Testing

struct FingerSwipeTrackerTests {
    private var finger = SimulatedFinger()

    // MARK: Direction

    @Test mutating func aFastFirstDropGoesBack() {
        #expect(finger.drop() < 0)
        #expect(finger.moveBackUp() == 0)
        #expect(finger.drop() < -SimulatedFinger.swipeLength + 1)
    }

    @Test mutating func aFlickAfterASlowDipReadsOn() {
        #expect(finger.dip() == 0)
        #expect(finger.flick() > 0)
        #expect(finger.dip() == 0)
    }

    @Test(arguments: [3, 4, 9])
    mutating func aFlickFromAHangingHandReadsOnEvenIfTheDipWasFaster(dipFrames: Int) {
        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: dipFrames, palmRise: -0.2) == 0)
        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 4) > 0)
    }

    /// The palm goes on tipping after the fingertip has stopped, so the end of the move is too early to judge.
    @Test mutating func aHandThatHangsLateStillMakesADip() {
        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 4, palmRise: 0.6, restFrames: 0) == 0)
        for palmRise in [0.4, 0.2, 0, 0] {
            #expect(finger.move(by: 0, frames: 1, palmRise: palmRise, restFrames: 0) == 0)
        }
    }

    @Test mutating func aDropThatEndsWithAHangingHandDoesNotChangeTheDirection() {
        _ = finger.drop()
        _ = finger.moveBackUp()
        for _ in 0..<2 {
            #expect(finger.move(by: -1.8, frames: 3, palmRise: 0.6, restFrames: 0) < 0)
            _ = finger.move(by: -0.6, frames: 1, palmRise: 0.05)
            #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 5) == 0)
        }
    }

    /// Recorded: the dip was fast enough to scroll as a drop before the hand hung down.
    @Test mutating func aFlickAfterAFastHangingDipChangesTheDirection() {
        _ = finger.drop()
        _ = finger.moveBackUp()
        _ = finger.move(by: -2, frames: 5, palmRise: 0.6, restFrames: 0)
        _ = finger.move(by: -0.4, frames: 1, palmRise: 0.05)

        #expect(finger.flick() > 0)
    }

    @Test mutating func aFirstDropWithAHiddenPalmCountsOnceTheFingerTurns() {
        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 4, palmRise: nil) == 0)
        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 9, palmRise: nil) < 0)
    }

    @Test mutating func readingOnRepeatsInOnePose() {
        for _ in 0..<4 {
            #expect(finger.dip() == 0)
            #expect(finger.flick() > 0)
        }
    }

    @Test(arguments: [6, 9])
    mutating func goingBackRepeatsInOnePose(framesBack: Int) {
        for _ in 0..<4 {
            #expect(finger.drop() < 0)
            #expect(finger.move(by: SimulatedFinger.swipeLength, frames: framesBack) == 0)
        }
    }

    @Test mutating func oneClearSwipeChangesTheDirection() {
        _ = finger.dip()
        _ = finger.flick()
        _ = finger.dip()
        _ = finger.move(by: SimulatedFinger.swipeLength, frames: 9)
        #expect(finger.drop() < 0)
        #expect(finger.moveBackUp() == 0)

        #expect(finger.dip() < 0)
        #expect(finger.flick() > 0)
        #expect(finger.dip() == 0)
    }

    /// Recorded: drops started right after reading on, only a little faster than the moves back up.
    @Test mutating func unclearSwipesChangeTheDirectionWithinTwo() {
        for _ in 0..<3 {
            _ = finger.dip()
            _ = finger.flick()
        }
        for _ in 0..<2 {
            _ = finger.move(by: -SimulatedFinger.swipeLength, frames: 5)
            _ = finger.move(by: SimulatedFinger.swipeLength, frames: 8)
        }

        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 5) < 0)
        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 8) == 0)
    }

    @Test mutating func oneFastMoveBackDoesNotChangeTheDirection() {
        for _ in 0..<3 {
            _ = finger.drop()
            _ = finger.moveBackUp()
        }
        _ = finger.drop()

        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 4) == 0)
        #expect(finger.drop() < 0)
    }

    @Test mutating func laterSwipesMayBeSlowerThanMovingBack() {
        for _ in 0..<3 {
            _ = finger.drop()
            _ = finger.moveBackUp()
        }

        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 14) < -2)
    }

    @Test mutating func slowAndShortMovesSayNothingAboutTheDirection() {
        #expect(finger.move(by: -2, frames: 30) == 0)
        #expect(finger.move(by: 2, frames: 12) == 0)
        #expect(finger.move(by: 0.4, frames: 1) == 0)

        #expect(finger.drop() < 0)
    }

    @Test mutating func aSeriesOfShortMovesSaysNothingAboutTheDirection() {
        for _ in 0..<3 {
            _ = finger.move(by: -0.45, frames: 2)
            _ = finger.move(by: 0.45, frames: 12)
        }

        // Only a little faster than typical, so any evidence for reading on would outweigh it.
        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 5, palmRise: 0.6) < 0)
    }

    // MARK: Strength

    /// By then the finger has stopped, so only the top speed tells how hard the swipe was.
    @Test(arguments: [3, 4])
    mutating func aSwipeRecognizedLateDoesNotJumpButReportsItsSpeed(frames: Int) {
        #expect(isClose(finger.move(by: -SimulatedFinger.swipeLength, frames: frames), -1))
        #expect(isClose(finger.topScrollSpeed, SimulatedFinger.swipeLength / Double(frames) / SimulatedFinger.frameInterval))
    }

    // MARK: Movements that are not swipes

    @Test mutating func movingTheWholeHandNeverScrolls() {
        #expect(finger.move(by: -SimulatedFinger.swipeLength, frames: 4, knuckleShare: 0.9) == 0)
        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 4, knuckleShare: 0.9) == 0)
    }

    /// Recorded: the hand was still rising when the pose was recognized.
    @Test mutating func raisingTheHandFirstSaysNothingAboutTheDirection() {
        #expect(finger.move(by: SimulatedFinger.swipeLength, frames: 12, knuckleShare: 1) == 0)
        #expect(finger.dip() == 0)
        #expect(finger.flick() > 0)
    }

    @Test mutating func loweringTheHandAfterASwipeAddsNothing() {
        _ = finger.drop()
        #expect(finger.move(by: -3, frames: 10, knuckleShare: 1) == 0)
    }

    @Test mutating func aSwipeStillCountsAfterTheWholeHandMoved() {
        _ = finger.drop()
        _ = finger.moveBackUp()
        _ = finger.move(by: 1, frames: 10, knuckleShare: 1)

        #expect(finger.drop() < 0)
    }

    @Test(arguments: [3.0, -3.0])
    mutating func oneMisplacedFingertipIsNotASwipe(error: Double) {
        _ = finger.drop()
        _ = finger.moveBackUp()
        #expect(finger.move(by: error, frames: 1, restFrames: 0) == 0)
        #expect(finger.move(by: -error, frames: 1) == 0)
    }

    @Test mutating func aSwipeSurvivesLostFrames() {
        _ = finger.dip()
        _ = finger.flick()
        _ = finger.dip()
        _ = finger.move(by: 0.6, frames: 1, restFrames: 0)
        finger.skipFrames(3)

        #expect(finger.move(by: 1.8, frames: 1) > 0)
    }

    @Test mutating func aStillFingerDoesNotScroll() {
        _ = finger.drop()
        for _ in 0..<50 {
            #expect(finger.move(by: 0.1, frames: 1, restFrames: 0) == 0)
            #expect(finger.move(by: -0.1, frames: 1, restFrames: 0) == 0)
        }
    }

    private func isClose(_ distance: Double, _ expected: Double) -> Bool {
        abs(distance - expected) < 1e-9
    }
}
