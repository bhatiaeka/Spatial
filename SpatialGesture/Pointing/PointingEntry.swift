import Foundation

/// When following starts (F2 to F4, G2). What the finger did until then never moves the cursor.
struct PointingEntry: Sendable {
    /// What has to be known about the hand besides its pose.
    struct HandSituation: Sendable {
        let isInActiveZone: Bool
        /// Up for as long as every gesture needs.
        let isReady: Bool
        let isScrollingOrZooming: Bool
        /// Pointing ended a moment ago, and nothing else has started since (F4).
        let isPointingAgain: Bool
    }

    private struct Hold {
        let since: TimeInterval
        var latestAt: TimeInterval
        var hasSeenThumb = false
        var handLengths: [Double] = []
    }

    private let config: PointingConfig
    private var hold: Hold?
    /// Smoothed, in frame space.
    private var latestPalm: (time: TimeInterval, height: Double)?

    init(config: PointingConfig) {
        self.config = config
    }

    mutating func reset() {
        hold = nil
    }

    /// Call for every picture, also while pointing.
    mutating func rememberPalm(in picture: CameraPicture) {
        guard let palm = picture.smoothedHand?.frameLandmarks[.middleMCP] else { return }
        latestPalm = (picture.hostTime, palm.y)
    }

    /// Returns the hand size to point with once everything is true that a start needs.
    mutating func handSizeToStart(with picture: CameraPicture, in situation: HandSituation) -> Double? {
        let time = picture.hostTime
        if let latestAt = hold?.latestAt, time - latestAt > config.longestGapInHoldSeconds {
            hold = nil
        }
        guard situation.isInActiveZone, let hand = picture.smoothedHand,
              let handLength = hand.handSpace?.wristToMiddleMCPDistance,
              picture.unsmoothed?[.indexTip] != nil,
              case let start = PointingPose(hand.frameLandmarks).start(handLength: handLength, config: config),
              start != .no else {
            // A scroll or zoom only ends for a pose that is held without a break.
            if situation.isScrollingOrZooming { hold = nil }
            return nil
        }
        var hold = hold ?? Hold(since: time, latestAt: time)
        hold.latestAt = time
        hold.hasSeenThumb = hold.hasSeenThumb || start == .complete
        hold.handLengths.append(handLength)
        self.hold = hold

        // The hold may begin before the hand has been up long enough.
        guard situation.isReady, hold.hasSeenThumb, time - hold.since >= secondsToHold(in: situation) - 1e-6,
              let handSize = hold.handLengths.middleValue,
              hasArrived(hand, handSize: handSize, at: time) else { return nil }
        self.hold = nil
        return handSize
    }

    private func secondsToHold(in situation: HandSituation) -> TimeInterval {
        if situation.isScrollingOrZooming { return config.entrySecondsFromOtherGesture }
        return situation.isPointingAgain ? config.entrySecondsAgain : config.entrySeconds
    }

    private func hasArrived(_ hand: HandFrame, handSize: Double, at time: TimeInterval) -> Bool {
        guard let palm = hand.frameLandmarks[.middleMCP], let latestPalm, time > latestPalm.time,
              time - latestPalm.time <= config.longestPictureGapSeconds else { return false }
        let palmSpeed = (palm.y - latestPalm.height) / handSize / (time - latestPalm.time)
        return config.palmSpeedToStart.contains(palmSpeed)
    }
}
