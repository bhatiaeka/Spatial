import Foundation
import Testing

/// Which movements of the palm count as falling (F14).
struct PalmFallTests {
    private var fall = PalmFall(config: PointingConfig())

    @Test(arguments: [HandJoint.wrist, .indexMCP, .middleMCP, .littleMCP])
    mutating func oneJointThatJumpsDownIsNotAFall(_ joint: HandJoint) {
        for picture in 0..<10 {
            var landmarks = pointingHand.landmarks
            if picture == 8 { landmarks[joint]?.y -= 0.1 }
            let time = Double(picture) / 30
            fall.update(with: landmarks, at: time)

            #expect(!fall.isFalling(at: time, handSize: 0.2))
        }
    }

    @Test mutating func anEarlierMoveDownIsNotPartOfTheFallAfterTheHandWasHidden() throws {
        var hand = pointingHand
        var time = 0.0
        /// One hand length per second.
        func moveDown(for seconds: Double, isSeen: Bool) {
            for _ in 0..<Int((seconds * 30).rounded()) {
                fall.update(with: isSeen ? hand.landmarks : nil, at: time)
                hand = hand.moved(0, -1.0 / 30)
                time += 1.0 / 30
            }
        }
        moveDown(for: 0.3, isSeen: true)
        moveDown(for: 0.2, isSeen: false)
        let seenAgainAt = time
        moveDown(for: 0.3, isSeen: true)

        #expect(try #require(fall.beginningOfFall(handSize: 0.2)) > seenAgainAt - 0.02)
    }

    /// Downward, in hand lengths per second, from picture to picture. The fall begins with the picture before the first
    /// of these that belongs to it.
    @Test(arguments: [
        ([0, 0, 1, 1, 1], 2), ([0, 0, 0.5, 0.5, 1], 2), ([0, 0, 0.3, 0.3, 1], 4),
        ([0, 0, 1, 0.1, 1], 2), ([0, 1, 0.1, 0.1, 1], 4)
    ])
    mutating func aFallBeginsBeforeItsFirstQuickPicture(_ speeds: [Double], _ beginning: Int) throws {
        var hand = pointingHand
        fall.update(with: hand.landmarks, at: 0)
        for (index, speed) in speeds.enumerated() {
            hand = hand.moved(0, -speed / 30)
            fall.update(with: hand.landmarks, at: Double(index + 1) / 30)
        }

        #expect(abs(try #require(fall.beginningOfFall(handSize: 0.2)) - Double(beginning) / 30) < 1e-6)
    }
}
