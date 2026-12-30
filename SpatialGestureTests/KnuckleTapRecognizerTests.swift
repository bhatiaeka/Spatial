import Foundation
import Testing

struct KnuckleTapRecognizerTests {
    // MARK: K1

    @Test(arguments: [0.26, 0.38], [0.17, 0.23])
    func aQuickTapIsAClick(_ closing: Double, _ seconds: TimeInterval) throws {
        var watcher = TapWatcher()
        watcher.rest()
        let start = watcher.time
        watcher.tap(by: closing, for: seconds)
        watcher.rest()

        let tap = try #require(watcher.taps.first)
        #expect(watcher.taps.count == 1)
        #expect(tap.endTime - start < seconds + 0.04)
        #expect(tap.clickPictureTime < start + 0.05)
    }

    @Test func aSlowOrSmallMovementIsNoClick() {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.tap(for: 1)
        watcher.rest()
        watcher.tap(by: 0.15, for: 0.13)
        watcher.rest()

        #expect(watcher.taps.isEmpty)
    }

    @Test func aThumbThatStaysOnTheKnuckleIsNoClickAlsoNotWhenItLeaves() {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.1) { 1 - 0.9 * $0 }
        watcher.moveThumb(for: 1) { _ in 0.1 }
        watcher.rest()

        #expect(watcher.taps.isEmpty)
    }

    /// Also if the picture in which the thumb is open again is the first one after the limit.
    @Test(arguments: [(0.4, 1), (0.55, 0)])
    func aThumbThatOpensTooLateIsNoClick(_ secondsUnseen: TimeInterval, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.1) { 1 - 0.9 * $0 }
        watcher.skip(for: secondsUnseen)
        watcher.rest()

        #expect(watcher.taps.count == clickCount)
    }

    @Test func quickTapsOneAfterTheOtherAreAllClicks() {
        var watcher = TapWatcher()
        watcher.rest()
        for _ in 0..<3 {
            watcher.tap()
            watcher.rest(for: 0.13)
        }

        #expect(watcher.taps.count == 3)
    }

    /// Nobody taps twice within three pictures.
    @Test func aThumbThatShakesOnceMoreIsOnlyOneClick() {
        var watcher = TapWatcher()
        watcher.rest()
        for distance in [0.6, 0.1, 0.8, 0.7, 0.1, 0.8] {
            watcher.moveThumb(for: SimulatedMac.secondsPerPicture) { _ in distance }
        }
        watcher.rest()

        #expect(watcher.taps.count == 1)
    }

    /// Slower than 2.5 hand lengths per second. The thumb closes over 0.3 s in both.
    @Test(arguments: [(0.1, 1), (0.35, 0)])
    func aSlowTapHasToBounce(_ secondsToOpen: TimeInterval, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.3) { 1 - 0.85 * smoothStep($0) }
        watcher.moveThumb(for: secondsToOpen) { 0.15 + 0.85 * $0 }
        watcher.rest()

        #expect(watcher.taps.count == clickCount)
    }

    /// Quick at first, then the thumb creeps closer.
    @Test(arguments: [(0.15, 1), (0.6, 0)])
    func aSlowTapHasToCloseInTimeToo(_ secondsCreeping: TimeInterval, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.15) { 1 - 0.6 * $0 }
        watcher.moveThumb(for: secondsCreeping) { 0.4 - 0.3 * $0 }
        watcher.moveThumb(for: 0.1) { 0.1 + 0.9 * $0 }
        watcher.rest()

        #expect(watcher.taps.count == clickCount)
    }

    /// At 1.9 and at 1.2 hand lengths per second. Both bounce.
    @Test(arguments: [(0.17, 1), (0.27, 0)])
    func aThumbThatClosesTooSlowlyIsNoClick(_ secondsToClose: TimeInterval, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: secondsToClose) { 1 - 0.8 * $0 }
        watcher.moveThumb(for: 0.1) { 0.2 + 0.8 * $0 }
        watcher.rest()

        #expect(watcher.taps.count == clickCount)
    }

    /// The camera gives only every second picture in dim light.
    @Test func aTapInFewPicturesIsAClick() {
        let distances = Array(repeating: 1, count: 18) + [0.75, 0.2, 0.25, 0.8, 1]
        var watcher = TapWatcher()
        for distance in distances {
            watcher.moveThumb(for: SimulatedMac.secondsPerPicture) { _ in distance }
            watcher.skip(for: SimulatedMac.secondsPerPicture)
        }

        #expect(watcher.taps.count == 1)
    }

    @Test func aThumbThatIsHiddenForAPictureStillTaps() {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.tap { share, hand in
            if abs(share - 0.5) < 0.05 { hand.hidden = [.thumbTip] }
        }
        watcher.rest()

        #expect(watcher.taps.count == 1)
    }

    // MARK: The hand

    @Test func aHandThatMovesOrBendsMeanwhileDoesNotClick() {
        let changes: [(Double, inout SimulatedHand) -> Void] = [
            // Only while the thumb opens, when the fingertip may move.
            { share, hand in hand.index = share < 0.6 ? 1.35 : 1.2 },
            { share, hand in hand.palm.x += 0.3 * hand.length * share },
            { share, hand in hand.indexTipOffset.x = 0.3 * sin(.pi * share) }
        ]
        for change in changes {
            var watcher = TapWatcher()
            watcher.rest()
            watcher.tap(change)
            #expect(watcher.taps.isEmpty)
        }
    }

    /// In hand lengths per second, until right before the tap.
    @Test(arguments: [(1.4, 1), (1.6, 0)])
    func theFingertipHasToBeCalmBefore(_ speed: Double, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest(pointingHand.moved(-0.5 * speed))
        watcher.show(for: 0.5) { pointingHand.moved(0.5 * speed * ($0 - 1)) }
        watcher.tap()

        #expect(watcher.taps.count == clickCount)
    }

    /// It points for 0.2 of the 0.3 s before the tap. The thumb moves out meanwhile, so that the start of the tap is
    /// clear.
    @Test(arguments: [(ContinuousGesture.point, 1), (nil, 0)])
    func theHandHasToPointForAMomentBefore(_ gestureBefore: ContinuousGesture?, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.activeGesture = gestureBefore
        watcher.rest()
        watcher.activeGesture = .point
        watcher.moveThumb(for: 0.2) { 1 + 0.2 * $0 }
        watcher.moveThumb(for: 0.27) { 1.2 - sin(.pi * $0) }

        #expect(watcher.taps.count == clickCount)
    }

    @Test(arguments: [HandJoint.indexTip, .middleMCP])
    func withoutTheJointsThatAreMeasuredNothingClicks(_ joint: HandJoint) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.rest(for: 0.4, pointingHand.with { $0.hidden = [joint] })
        watcher.tap { _, hand in hand.hidden = [joint] }

        #expect(watcher.taps.isEmpty)
    }

    // MARK: K2

    @Test(arguments: [ContinuousGesture.scroll, .zoom], [(0.7, 0), (1.1, 1)])
    func thePageHasToRestForASecond(_ gesture: ContinuousGesture, _ rest: (seconds: TimeInterval, clickCount: Int)) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.activeGesture = gesture
        watcher.rest(for: 0.2)
        watcher.activeGesture = .point
        // The start of a tap may be found a little too early while the thumb rests.
        watcher.rest(for: rest.seconds + (rest.clickCount == 1 ? KnuckleTapConfig().maxSecondsToGetFast : 0))
        watcher.tap()

        #expect(watcher.taps.count == rest.clickCount)
    }

    /// The tap takes so long that the page rested for more than 1 s when it is over. The thumb moves out first, so that
    /// the start of the tap is clear.
    @Test(arguments: [(0.6, 0), (0.9, 1)])
    func thePageHasToRestBeforeALongTapToo(_ secondsOfRest: TimeInterval, _ clickCount: Int) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.activeGesture = .scroll
        watcher.rest(for: 0.2)
        watcher.activeGesture = .point
        watcher.rest(for: secondsOfRest)
        watcher.moveThumb(for: 0.2) { 1 + 0.2 * $0 }
        watcher.moveThumb(for: 0.1) { 1.2 - 1.1 * $0 }
        watcher.moveThumb(for: 0.4) { _ in 0.1 }
        watcher.moveThumb(for: 0.1) { 0.1 + 0.9 * $0 }
        watcher.rest()

        #expect(watcher.taps.count == clickCount)
    }

    @Test(arguments: [ContinuousGesture.scroll, .zoom, nil])
    func pointingThatEndsDuringTheTapPreventsTheClick(_ gesture: ContinuousGesture?) {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.13) { 1 - 0.85 * $0 }
        watcher.activeGesture = gesture
        watcher.moveThumb(for: 0.13) { 0.15 + 0.85 * $0 }

        #expect(watcher.taps.isEmpty)
    }

    // MARK: K3

    /// Also if the thumb crept up to 0.02 closer first.
    @Test func theClickBelongsToThePictureBeforeTheThumbCloses() throws {
        var watcher = TapWatcher()
        watcher.rest()
        watcher.moveThumb(for: 0.2) { 1 - 0.04 * $0 }
        let start = watcher.time
        watcher.moveThumb(for: 0.27) { 0.96 - 0.8 * sin(.pi * $0) }

        let tap = try #require(watcher.taps.first)
        #expect(abs(tap.clickPictureTime - start) < 0.001)
    }
}
