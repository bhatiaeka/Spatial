import Foundation

/// Whether the hand points down or at the camera, which makes it and its fingers look short (F9).
struct HandTilt: Sendable {
    private let config: PointingConfig
    /// Of the latest moments in which the hand was upright.
    private var uprightLengths: [(time: TimeInterval, length: Double)]
    private var tiltedSince: TimeInterval?

    init(config: PointingConfig, handLength: Double, at time: TimeInterval) {
        self.config = config
        uprightLengths = [(time, handLength)]
    }

    /// `handLength` is `nil` while the palm is hidden. After a while the hand no longer counts as tilted, whatever it
    /// looks like, and the way it looks then becomes the upright one.
    mutating func update(handLength: Double?, at time: TimeInterval) -> Bool {
        if let handLength {
            if tiltedSince == nil {
                // Kept while the hand is tilted. A hand that shrinks slowly leans back, and never gets this far.
                uprightLengths.removeAll { time - $0.time > config.tiltWithinSeconds }
            }
            guard isSmall(handLength) else {
                tiltedSince = nil
                uprightLengths.append((time, handLength))
                return false
            }
        }
        let since = tiltedSince ?? time
        tiltedSince = since
        guard time - since > config.longestTiltSeconds else { return true }
        if let handLength {
            tiltedSince = nil
            uprightLengths = [(time, handLength)]
        }
        return false
    }

    private func isSmall(_ handLength: Double) -> Bool {
        guard let longest = uprightLengths.map(\.length).max() else { return false }
        return handLength < longest * config.tiltedBelowFraction
    }
}
