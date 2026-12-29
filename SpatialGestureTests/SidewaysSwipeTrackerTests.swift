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

    /// Returns the distance that scrolls.
    private mutating func move(by travel: Double, frames: Int) -> Double {
        (0..<frames).reduce(0) { distance, _ in
            tipOffset += travel / Double(frames)
            frameCount += 1
            let hand = makeHandFrame(
                at: Double(frameCount) / 30,
                handScale: Self.firstHandScale,
                indexTipOffset: 0.6,
                indexTipSideOffset: tipOffset,
                middleTipOffset: SIMD2(tipOffset, 0.6)
            )
            return distance + tracker.swipeProgress(movingTo: hand, handScale: handScale).distance
        }
    }
}
