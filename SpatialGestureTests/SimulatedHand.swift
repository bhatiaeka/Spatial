import Foundation
import simd

/// A hand that points up with the index finger unless changed.
let pointingHand = SimulatedHand()

/// How a hand looks in one camera picture, with every joint that the pointing rules read.
struct SimulatedHand: Sendable {
    /// The middle knuckle in frame space: x to the user's right, y up, in frame heights.
    var palm = SIMD2(0.89, 0.6)
    /// From the wrist to the middle knuckle, in frame heights.
    var length = 0.2
    /// Tip-to-wrist distance divided by PIP-to-wrist distance.
    var index = 1.35
    var middle = 0.8
    var ring = 0.8
    var little = 0.8
    /// Seen from the index knuckle, in hand lengths.
    var thumb = SIMD2(-0.35, 0.2)
    /// Where the thumb begins, also seen from the index knuckle. Undetected unless given.
    var thumbKnuckle: SIMD2<Double>?
    /// An extra way of the index fingertip, in hand lengths.
    var indexTipOffset = SIMD2<Double>.zero
    /// Replaces `index` by a finger with all its joints: the way from the knuckle to the tip, in hand lengths.
    var straightFinger: SIMD2<Double>?
    /// How far the last part of `straightFinger` is folded back. 1 is completely.
    var fold = 0.0
    var hidden: Set<HandJoint> = []

    /// In frame space.
    var landmarks: HandLandmarks {
        let wrist = palm - SIMD2(0, length)
        let indexKnuckle = wrist + SIMD2(-0.2, 0.97) * length
        var landmarks = HandLandmarks()
        landmarks[.wrist] = wrist
        landmarks[.middleMCP] = palm
        landmarks[.indexMCP] = indexKnuckle
        landmarks[.littleMCP] = wrist + SIMD2(0.45, 0.85) * length
        let fingers: [(pip: HandJoint, tip: HandJoint, pipPlace: SIMD2<Double>, ratio: Double)] = [
            (.indexPIP, .indexTip, SIMD2(-0.2, 1.45), index),
            (.middlePIP, .middleTip, SIMD2(0, 1.5), middle),
            (.ringPIP, .ringTip, SIMD2(0.2, 1.4), ring),
            (.littlePIP, .littleTip, SIMD2(0.45, 1.25), little)
        ]
        for finger in fingers {
            landmarks[finger.pip] = wrist + finger.pipPlace * length
            landmarks[finger.tip] = wrist + finger.pipPlace * finger.ratio * length
        }
        if let straightFinger {
            landmarks[.indexPIP] = indexKnuckle + 0.45 * straightFinger * length
            landmarks[.indexDIP] = indexKnuckle + 0.7 * straightFinger * length
            landmarks[.indexTip] = indexKnuckle + (0.7 + 0.3 * (1 - 2 * fold)) * straightFinger * length
        }
        landmarks[.indexTip]? += indexTipOffset * length
        landmarks[.thumbTip] = indexKnuckle + thumb * length
        landmarks[.thumbMP] = thumbKnuckle.map { indexKnuckle + $0 * length }
        for joint in hidden { landmarks[joint] = nil }
        return landmarks
    }

    /// As the camera reports it. `noise` is the standard deviation of every joint, in frame heights.
    func detected(noise: Double, random: inout SeededRandom) -> DetectedHand {
        DetectedHand(chirality: .right, visionLandmarks: landmarks.mapPositions { position in
            let x = position.x + noise * random.nextNormal(), y = position.y + noise * random.nextNormal()
            return SIMD2(1 - x / testAspectRatio, y)
        })
    }

    /// In hand lengths, to the right and up.
    func moved(_ x: Double = 0, _ y: Double = 0) -> SimulatedHand {
        with { $0.palm += SIMD2(x, y) * length }
    }

    func with(_ change: (inout SimulatedHand) -> Void) -> SimulatedHand {
        var hand = self
        change(&hand)
        return hand
    }
}

/// From 0 to 1 as an arm moves: slow, fast, slow.
func smoothStep(_ share: Double) -> Double {
    let share = min(max(share, 0), 1)
    return share * share * share * (10 - 15 * share + 6 * share * share)
}

/// The same numbers in every run (SplitMix64).
struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    /// Normally distributed around 0, with a standard deviation of 1.
    mutating func nextNormal() -> Double {
        let radius = Double.random(in: 1e-12..<1, using: &self), angle = Double.random(in: 0..<1, using: &self)
        return (-2 * log(radius)).squareRoot() * cos(2 * .pi * angle)
    }
}
