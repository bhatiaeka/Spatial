import Foundation
import simd

/// How the palm moves from picture to picture, from the joints before smoothing: whether the hand falls, and where the
/// fall began (Section 4 of the plan).
struct PalmFall: Sendable {
    private struct Speed {
        let time: TimeInterval
        /// Frame heights per second, negative downward.
        let value: Double
    }

    private struct Palm {
        let time: TimeInterval
        let position: SIMD2<Double>
    }

    /// The palm is further from where it was in the last picture than one hand can move (F15).
    struct Jump: Sendable {
        /// The picture before it.
        let since: TimeInterval
        /// A quick hand blurs, and its palm is then found again in the wrong place.
        let isSameHand: Bool
    }

    private struct Way {
        let since: TimeInterval
        let seconds: TimeInterval
        let distance: SIMD2<Double>
    }

    private static let joints: [HandJoint] = [.wrist, .indexMCP, .middleMCP, .littleMCP]
    /// With three joints, one that jumps does not change the middle value.
    private static let minJointCount = 3
    /// Longer than the slowest drop of a hand.
    private static let memorySeconds: TimeInterval = 5
    /// After a longer time out of sight the palm may be anywhere.
    private static let longestWaySeconds: TimeInterval = 0.2
    /// Longer than from one picture to the next, and shorter than two.
    private static let skippedPictureSeconds: TimeInterval = 0.05

    private let config: PointingConfig
    private var latestHeights: [HandJoint: (time: TimeInterval, height: Double)] = [:]
    private var latestPalm: Palm?
    /// To this picture, from the one in which the palm was last seen.
    private var latestWay: Way?
    /// Only of pictures in which enough joints were seen.
    private var speeds: [Speed] = []
    private var latestSpeed: Double?

    init(config: PointingConfig) {
        self.config = config
    }

    mutating func update(with unsmoothed: HandLandmarks?, at time: TimeInterval) {
        speeds.removeAll { time - $0.time > Self.memorySeconds }
        latestWay = nil
        latestSpeed = nil
        guard let unsmoothed else { return }
        if let palm = unsmoothed[.middleMCP] {
            if let latestPalm, time - latestPalm.time < Self.longestWaySeconds {
                latestWay = Way(
                    since: latestPalm.time,
                    seconds: time - latestPalm.time,
                    distance: palm - latestPalm.position
                )
            }
            latestPalm = Palm(time: time, position: palm)
        }
        latestSpeed = middleSpeed(of: unsmoothed, at: time)
        if let latestSpeed {
            speeds.append(Speed(time: time, value: latestSpeed))
        }
    }

    /// Downward, in hand lengths per second. `nil` if this picture has no palm speed.
    func fallSpeed(handSize: Double) -> Double? {
        latestSpeed.map { -$0 / handSize }
    }

    /// Now or a moment ago.
    func isFalling(at time: TimeInterval, handSize: Double) -> Bool {
        speeds.contains {
            (0...config.fallMemorySeconds).contains(time - $0.time) && -$0.value / handSize > config.fallSpeed
        }
    }

    /// The picture just before the first fast one. `nil` if nothing fell.
    func beginningOfFall(handSize: Double) -> TimeInterval? {
        guard let latestFast = speeds.lastIndex(where: { -$0.value / handSize > config.fallSpeed }) else { return nil }
        var beginning = speeds[latestFast].time
        var wasSlower = false
        for index in speeds[...latestFast].indices.reversed() {
            if index < latestFast, hasGap(after: index) { break }
            if -speeds[index].value / handSize > config.fallSpeedToGoOnBack {
                wasSlower = false
                let hasPictureBefore = index > 0 && !hasGap(after: index - 1)
                beginning = hasPictureBefore ? speeds[index - 1].time : speeds[index].time
            } else if wasSlower {
                break
            } else {
                // One slower picture in between is noise.
                wasSlower = true
            }
        }
        return beginning
    }

    /// The jump itself does not count as falling: another hand can be a little lower.
    func jump(handSize: Double) -> Jump? {
        guard let latestWay else { return nil }
        let longestWay = config.jumpToOtherHand * (latestWay.seconds > Self.skippedPictureSeconds ? 2 : 1)
        guard simd_length(latestWay.distance) / handSize > longestWay else { return nil }
        let isMostlyDown = abs(latestWay.distance.y) > abs(latestWay.distance.x)
        let isSameHand = latestWay.distance.y < 0
            && (isMostlyDown || isFalling(at: latestWay.since, handSize: handSize))
        return Jump(since: latestWay.since, isSameHand: isSameHand)
    }

    private func hasGap(after index: Int) -> Bool {
        speeds[index + 1].time - speeds[index].time > config.longestFallGapSeconds
    }

    private mutating func middleSpeed(of unsmoothed: HandLandmarks, at time: TimeInterval) -> Double? {
        var jointSpeeds: [Double] = []
        for joint in Self.joints {
            guard let height = unsmoothed[joint]?.y else { continue }
            if let latest = latestHeights[joint], time > latest.time,
               time - latest.time <= config.longestPictureGapSeconds {
                jointSpeeds.append((height - latest.height) / (time - latest.time))
            }
            latestHeights[joint] = (time, height)
        }
        guard jointSpeeds.count >= Self.minJointCount else { return nil }
        return jointSpeeds.middleValue
    }
}

extension [Double] {
    /// The median. `nil` if there are no values.
    var middleValue: Double? {
        guard !isEmpty else { return nil }
        let sorted = sorted()
        return (sorted[(count - 1) / 2] + sorted[count / 2]) / 2
    }
}
