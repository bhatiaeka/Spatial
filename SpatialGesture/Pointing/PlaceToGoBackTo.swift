import Foundation

/// Which camera picture the cursor goes back to when the user lets go (F13, F14). Bending the finger and lowering the
/// hand both move the fingertip before they can be recognized.
struct PlaceToGoBackTo: Sendable {
    private struct FollowedPicture {
        let time: TimeInterval
        /// `nil` while the hand is tilted so far that it hides the ratio.
        let indexRatio: Double?
        /// `nil` right after a start or a stop, when it is not known.
        let fingerSpeed: Double?
    }

    private struct Tip {
        let since: TimeInterval
        let placeBefore: TimeInterval?
    }

    private let config: PointingConfig
    /// Only pictures in which the cursor followed.
    private var followed: [FollowedPicture] = []
    /// Set while the finger is straight but points forward or down.
    private var tip: Tip?

    init(config: PointingConfig) {
        self.config = config
    }

    /// The real pointer has moved the cursor, so no earlier place counts any more.
    mutating func forgetPlaces() {
        followed = []
        tip = nil
    }

    mutating func addPicture(at time: TimeInterval, indexRatio: Double?, fingerSpeed: Double?) {
        followed.append(FollowedPicture(time: time, indexRatio: indexRatio, fingerSpeed: fingerSpeed))
        followed.removeAll { time - $0.time > config.placeMemorySeconds }
    }

    mutating func updateTip(isTipped: Bool, at time: TimeInterval) {
        guard isTipped else {
            tip = nil
            return
        }
        tip = tip ?? Tip(since: time, placeBefore: placeBeforeFingerMoved(at: time))
    }

    /// `time` is the first picture with a bent finger. `nil` if no place is known. The cursor then stays.
    func placeBeforeBend(at time: TimeInterval) -> TimeInterval? {
        placeBeforeTip(lettingGoAt: time) ?? placeBeforeFingerMoved(at: time)
    }

    /// The last picture with a nearly still finger before the fall, or else the one in which it was slowest.
    func placeBeforeFall(beginningAt beginning: TimeInterval) -> TimeInterval? {
        let before = followed.filter { (-1e-6...config.lookBackSeconds + 1e-6).contains(beginning - $0.time) }
        let still = before.last { ($0.fingerSpeed ?? .infinity) < config.nearlyStillSpeed }
            ?? before.min { ($0.fingerSpeed ?? .infinity) < ($1.fingerSpeed ?? .infinity) }
        return [still?.time, placeBeforeTip(lettingGoAt: beginning)].compactMap(\.self).min()
    }

    /// `nil` if the finger was not tipped, or for so long that it was a move down.
    private func placeBeforeTip(lettingGoAt time: TimeInterval) -> TimeInterval? {
        guard let tip, time - tip.since <= config.longestTipBeforeLettingGoSeconds else { return nil }
        return tip.placeBefore
    }

    /// The last picture with a nearly still finger, or else the one just before the ratio began to drop.
    private func placeBeforeFingerMoved(at time: TimeInterval) -> TimeInterval? {
        if let still = followed.last(where: {
            time - $0.time <= config.longestWayBackAfterBendSeconds + 1e-6
                && ($0.fingerSpeed ?? .infinity) < config.nearlyStillSpeed
        }) { return still.time }
        let recent = followed.filter { time - $0.time <= config.ratioMemorySeconds + 1e-6 }
        guard let middleRatio = recent.map({ $0.indexRatio ?? .infinity }).middleValue else { return nil }
        return recent.last { ($0.indexRatio ?? .infinity) >= middleRatio - config.ratioDropOfBend }?.time
    }
}
