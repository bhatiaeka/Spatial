import Foundation
import simd

/// What the fingers look like in one picture (F1). In the unit of the landmarks it is made from.
struct PointingPose: Sendable {
    enum Start: Equatable {
        case no
        /// Does not break the hold, but does not complete it either.
        case withoutThumb
        case complete
    }

    let indexRatio: Double?
    let middleRatio: Double?
    let ringRatio: Double?
    let littleRatio: Double?
    /// From the knuckle straight to the tip, divided by the way along the joints. 1 is a straight finger, wherever it
    /// points.
    private let indexStraightness: Double?
    private let thumbToFingertip: Double?
    private let thumbToKnuckle: Double?
    /// The thumb tip as seen from the index knuckle: to either side of the hand, and along it towards the fingers.
    let thumbToSide: Double?
    private let thumbAlongHand: Double?
    /// Between the thumb and the index finger. 0 is parallel.
    private let thumbDegrees: Double?

    init(_ landmarks: HandLandmarks) {
        indexRatio = Self.ratio(.indexTip, .indexPIP, in: landmarks)
        middleRatio = Self.ratio(.middleTip, .middlePIP, in: landmarks)
        ringRatio = Self.ratio(.ringTip, .ringPIP, in: landmarks)
        littleRatio = Self.ratio(.littleTip, .littlePIP, in: landmarks)
        indexStraightness = Self.indexStraightness(in: landmarks)
        thumbToFingertip = Self.distance(.thumbTip, .indexTip, in: landmarks)
        thumbToKnuckle = Self.distance(.thumbTip, .indexMCP, in: landmarks)
        if let wrist = landmarks[.wrist], let middleKnuckle = landmarks[.middleMCP], wrist != middleKnuckle,
           let thumbTip = landmarks[.thumbTip], let indexKnuckle = landmarks[.indexMCP] {
            let handDirection = simd_normalize(middleKnuckle - wrist)
            thumbToSide = abs(simd_cross(handDirection, thumbTip - indexKnuckle).z)
            thumbAlongHand = simd_dot(handDirection, thumbTip - indexKnuckle)
        } else {
            (thumbToSide, thumbAlongHand) = (nil, nil)
        }
        thumbDegrees = Self.thumbDegrees(in: landmarks)
    }

    /// `handLength` in the unit of the landmarks.
    func start(handLength: Double, config: PointingConfig) -> Start {
        guard let indexRatio, indexRatio > config.minIndexRatioToStart,
              let middleRatio, middleRatio < config.maxOtherRatioToStart,
              let ringRatio, ringRatio < config.maxOtherRatioToStart,
              let littleRatio, littleRatio < config.maxOtherRatioToStart else { return .no }
        guard let thumbToFingertip, let thumbToKnuckle else { return .withoutThumb }
        let isThumbNearKnuckle = thumbToKnuckle / handLength < config.maxThumbToKnuckleToStart
        guard isThumbNearKnuckle || isThumbFolded(handLength: handLength, config: config),
              thumbToFingertip / handLength >= config.minThumbToFingertipToStart else { return .no }
        return .complete
    }

    /// A finger with a hidden joint is judged by its ratio alone.
    func isIndexBent(config: PointingConfig) -> Bool {
        isIndexShort(config: config) && (indexStraightness ?? 0) < config.minStraightnessOfTippedFinger
    }

    /// Without every joint, a finger that is only tipped forward cannot be told from a bent one.
    var isWholeIndexSeen: Bool { indexStraightness != nil }

    /// Bent, or tipped forward.
    func isIndexShort(config: PointingConfig) -> Bool {
        (indexRatio ?? 0) < config.minIndexRatioToGoOn
    }

    /// Where the thumb is when zooming out starts. `handSize` in the unit of the landmarks. A hidden thumb is not out.
    func isThumbOut(beyond minThumbToSide: Double, handSize: Double, config: PointingConfig) -> Bool {
        guard let thumbToSide, thumbToSide / handSize >= minThumbToSide else { return false }
        return thumbDegrees.map { $0 >= config.minDegreesOfThumbOut } ?? true
    }

    func isThumbNearFingertip(handSize: Double, config: PointingConfig) -> Bool {
        thumbToFingertip.map { $0 / handSize <= config.minThumbToFingertipToGoOn } ?? false
    }

    /// Stricter than while pointing. In a zoom, the thumb often runs parallel to the finger too.
    private func isThumbFolded(handLength: Double, config: PointingConfig) -> Bool {
        guard let thumbToSide, let thumbAlongHand else { return false }
        return thumbToSide / handLength < config.maxFoldedThumbToSide && thumbAlongHand < 0
    }

    private static func distance(_ first: HandJoint, _ second: HandJoint, in landmarks: HandLandmarks) -> Double? {
        guard let first = landmarks[first], let second = landmarks[second] else { return nil }
        return simd_distance(first, second)
    }

    private static func ratio(_ tip: HandJoint, _ middleJoint: HandJoint, in landmarks: HandLandmarks) -> Double? {
        guard let tipToWrist = distance(tip, .wrist, in: landmarks),
              let middleJointToWrist = distance(middleJoint, .wrist, in: landmarks) else { return nil }
        return tipToWrist / middleJointToWrist
    }

    private static func indexStraightness(in landmarks: HandLandmarks) -> Double? {
        guard let straightWay = distance(.indexMCP, .indexTip, in: landmarks),
              let first = distance(.indexMCP, .indexPIP, in: landmarks),
              let second = distance(.indexPIP, .indexDIP, in: landmarks),
              let third = distance(.indexDIP, .indexTip, in: landmarks) else { return nil }
        return straightWay / (first + second + third)
    }

    private static func thumbDegrees(in landmarks: HandLandmarks) -> Double? {
        guard let thumbTip = landmarks[.thumbTip], let thumbKnuckle = landmarks[.thumbMP],
              let indexTip = landmarks[.indexTip], let indexKnuckle = landmarks[.indexMCP] else { return nil }
        let thumb = thumbTip - thumbKnuckle, index = indexTip - indexKnuckle
        return abs(atan2(simd_cross(thumb, index).z, simd_dot(thumb, index))) * 180 / .pi
    }
}
