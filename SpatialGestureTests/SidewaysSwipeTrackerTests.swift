import Foundation
import simd
import Testing

/// The hand can turn out to be larger than it looked, which rescales everything measured in hand lengths. Positions
/// here are in lengths of the hand as it looked at first.
struct SidewaysSwipeTrackerTests {
    private static let firstHandScale = 0.2

    private var tracker = SidewaysSwipeTracker(config: ScrollConfig())
    private var handScale = firstHandScale
    private var tipOffset = 0.0
    private var frameCount = 0

    @Test mutating func aRestingHandThatLooksLargerDoesNotSwipe() {
        _ = move(by: 0, frames: 10)
        handScale *= 1.25

        #expect(move(by: 0, frames: 10) == 0)
    }

    /// The way back would otherwise cover the same distance twice and count double against the swipes.
    @Test(arguments: 0..<5)
    mutating func theWayBackDoesNotCountWheneverTheHandLooksLarger(framesBefore: Int) {
        for _ in 0..<3 {
            #expect(move(by: 1.8, frames: 7) > 0)
            #expect(move(by: -1.8, frames: 12) == 0)
        }
        #expect(move(by: 1.8, frames: 7) > 0)
        var wayBack = 0.0
        for frame in 0..<5 {
            if frame == framesBefore { handScale *= 1.03 }
            // Two of these steps go just past the distance on which the speed is compared.
            wayBack += move(by: -0.355, frames: 1)
        }

        #expect(wayBack == 0)
    }

    /// The time out of sight would otherwise make the swipe look too slow.
    @Test mutating func aSwipeThatTheCameraLosesOnItsWayCounts() {
        _ = move(by: 0, frames: 10)
        _ = move(by: 0.2, frames: 1)
        frameCount += 8

        #expect(move(by: 1.1, frames: 1) > 0)
    }

    /// The camera mixes up the two fingertips just before it loses the middle one.
    @Test mutating func aMiddleFingertipThatIsLostEarlyDoesNotStopASwipe() {
        _ = move(by: 0, frames: 10)
        let start = move(by: 0.2, frames: 1, middleTip: SIMD2(0.1, 0.1))

        #expect(start + move(by: 1.2, frames: 3, middleTip: nil) > 0)
    }

    @Test mutating func fingertipsThatMoveApartInSightDoNotSwipe() {
        _ = move(by: 0, frames: 10)
        let start = move(by: 1, frames: 3, middleTip: SIMD2(0.1, 0.1))

        #expect(start + move(by: 0.4, frames: 2, middleTip: nil) == 0)
    }

    /// Returns the distance that scrolls.
    private mutating func move(by travel: Double, frames: Int) -> Double {
        move(by: travel, frames: frames) { SIMD2($0, 0.6) }
    }

    private mutating func move(by travel: Double, frames: Int, middleTip: SIMD2<Double>?) -> Double {
        move(by: travel, frames: frames) { _ in middleTip }
    }

    private mutating func move(
        by travel: Double,
        frames: Int,
        middleTip: (Double) -> SIMD2<Double>?
    ) -> Double {
        (0..<frames).reduce(0) { distance, _ in
            tipOffset += travel / Double(frames)
            frameCount += 1
            let hand = makeHandFrame(
                at: Double(frameCount) / 30,
                handScale: Self.firstHandScale,
                indexTipOffset: 0.6,
                indexTipSideOffset: tipOffset,
                middleTipOffset: middleTip(tipOffset)
            )
            return distance + tracker.swipeProgress(movingTo: hand, handScale: handScale).distance
        }
    }
}
