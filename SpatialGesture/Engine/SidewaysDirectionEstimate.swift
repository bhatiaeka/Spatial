import Foundation

enum SidewaysDirection: Double {
    case right = 1
    case left = -1

    var opposite: SidewaysDirection { self == .right ? .left : .right }
}

/// Estimates whether the user is swiping to the left or to the right.
///
/// Every swipe comes with a move the other way, which gets the hand ready before it or brings it back after it. Both
/// can be fast, but a swipe sets off faster. So each move is compared to the latest one the other way.
struct SidewaysDirectionEstimate: Sendable {
    private let config: SidewaysSwipeConfig
    /// Positive while the user seems to be swiping to the right, negative to the left.
    private var rightwardLean = 0.0
    private var latestSetOffSpeeds: [SidewaysDirection: Double] = [:]
    private var latestMovementAt: Date?

    init(config: SidewaysSwipeConfig) {
        self.config = config
    }

    mutating func learn(from direction: SidewaysDirection, setOffSpeed: Double, startedAt start: Date) {
        if let latestMovementAt, start.timeIntervalSince(latestMovementAt) > config.directionMemorySeconds {
            rightwardLean = 0
            latestSetOffSpeeds = [:]
        }
        let otherSpeed = latestSetOffSpeeds[direction.opposite] ?? config.typicalSetOffSpeed
        let lean = rightwardLean + log(setOffSpeed / otherSpeed) * direction.rawValue
        rightwardLean = min(max(lean, -config.maxDirectionLean), config.maxDirectionLean)
        latestSetOffSpeeds[direction] = setOffSpeed
    }

    mutating func noteMovement(at time: Date) {
        latestMovementAt = time
    }

    /// In doubt a move counts, but not against a swipe that came right before it.
    func allowsSwipe(_ direction: SidewaysDirection, isRightAfterOppositeSwipe: Bool) -> Bool {
        rightwardLean * direction.rawValue > (isRightAfterOppositeSwipe ? 0 : -config.undecidedDirectionLean)
    }

    /// The hand can turn out to be larger than it looked, which makes its earlier moves slower.
    mutating func scale(by factor: Double) {
        latestSetOffSpeeds = latestSetOffSpeeds.mapValues { $0 * factor }
    }
}
