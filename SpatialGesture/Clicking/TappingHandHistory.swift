import Foundation
import simd

/// Measures what the rules of a tap need in every picture, and remembers it for a moment. Uses the joints before
/// smoothing, because smoothing would make a quick tap smaller and slower.
struct TappingHandHistory: Sendable {
    /// Anything that cannot be measured is `nil`. Distances are in hand lengths, and speeds in hand lengths per second.
    struct Moment: Sendable {
        let time: TimeInterval
        let activeGesture: ContinuousGesture?
        /// In frame heights, and in frame space, as in `HandFrame`.
        let handLength: Double?
        let palm: SIMD2<Double>?
        let fingertip: SIMD2<Double>?
        let fingertipSpeed: Double?
        let indexRatio: Double?
        let thumbToKnuckle: Double?
        /// Positive while the thumb comes closer.
        let closingSpeed: Double?
    }

    /// The latest one is last.
    private(set) var moments: [Moment] = []

    private let config: KnuckleTapConfig
    private var handLengths: [(time: TimeInterval, length: Double)] = []

    init(config: KnuckleTapConfig) {
        self.config = config
    }

    mutating func add(_ picture: CameraPicture, activeGesture: ContinuousGesture?) -> Moment {
        let time = picture.hostTime
        let joints = picture.unsmoothed ?? HandLandmarks()
        let pose = PointingPose(joints)
        let handLength = handLength(with: joints, at: time)
        let thumbToKnuckle = handLength.flatMap { length in pose.thumbToKnuckle.map { $0 / length } }
        let moment = Moment(
            time: time,
            activeGesture: activeGesture,
            handLength: handLength,
            palm: joints[.middleMCP],
            fingertip: joints[.indexTip],
            fingertipSpeed: fingertipSpeed(to: joints[.indexTip], at: time, handLength: handLength),
            indexRatio: pose.indexRatio,
            thumbToKnuckle: thumbToKnuckle,
            closingSpeed: closingSpeed(to: thumbToKnuckle, at: time)
        )
        moments.append(moment)
        moments.removeAll { time - $0.time > config.memorySeconds }
        return moment
    }

    /// The median of the last second, so that a single wrong picture changes nothing.
    private mutating func handLength(with joints: HandLandmarks, at time: TimeInterval) -> Double? {
        if let wrist = joints[.wrist], let middleKnuckle = joints[.middleMCP] {
            handLengths.append((time, simd_distance(wrist, middleKnuckle)))
        }
        handLengths.removeAll { time - $0.time > config.handLengthMemorySeconds }
        return handLengths.map(\.length).middleValue
    }

    /// Pictures without a thumb are passed over.
    private func closingSpeed(to distance: Double?, at time: TimeInterval) -> Double? {
        let latest = moments.suffix(2 * config.picturesPerClosingSpeed).filter { $0.thumbToKnuckle != nil }
        guard latest.count >= config.picturesPerClosingSpeed, let distance,
              let start = latest.suffix(config.picturesPerClosingSpeed).first, let startDistance = start.thumbToKnuckle,
              time > start.time, time - start.time < config.longestClosingSpeedSeconds else { return nil }
        return (startDistance - distance) / (time - start.time)
    }

    private func fingertipSpeed(to fingertip: SIMD2<Double>?, at time: TimeInterval, handLength: Double?) -> Double? {
        guard moments.count >= config.picturesPerFingertipSpeed, let fingertip, let handLength else { return nil }
        let start = moments[moments.count - config.picturesPerFingertipSpeed]
        guard let startPlace = start.fingertip, time > start.time,
              time - start.time < config.longestFingertipSpeedSeconds else { return nil }
        return simd_distance(fingertip, startPlace) / handLength / (time - start.time)
    }
}
