import Foundation

/// Turns successive Vision detections into smoothed `HandFrame`s.
///
/// Smoothing runs in frame space, before the wrist becomes the origin, so wrist movement is
/// smoothed too.
struct HandFrameBuilder {
    private let unusedFilter: OneEuroFilter
    private var filters: [OneEuroFilter]
    private var trackedChirality = HandChirality.unknown

    init(filterParameters: OneEuroParameters, maximumGapSeconds: TimeInterval) {
        unusedFilter = OneEuroFilter(parameters: filterParameters, maximumGapSeconds: maximumGapSeconds)
        filters = HandJoint.allCases.map { [unusedFilter] _ in unusedFilter }
    }

    /// Returns `nil` when the wrist or middle knuckle is missing.
    mutating func makeFrame(from hand: DetectedHand, aspectRatio: Double, capturedAt: Date) -> HandFrame? {
        restartFiltersIfHandSwitched(to: hand.chirality)

        let unsmoothed = LandmarkNormalizer.frameSpace(fromVision: hand.visionLandmarks, aspectRatio: aspectRatio)
        let frameLandmarks = smooth(unsmoothed, at: capturedAt)
        guard let handSpace = LandmarkNormalizer.handSpace(fromFrame: frameLandmarks) else { return nil }
        return HandFrame(
            capturedAt: capturedAt,
            aspectRatio: aspectRatio,
            frameLandmarks: frameLandmarks,
            normalizedLandmarks: handSpace.landmarks,
            wristToMiddleMCPDistance: handSpace.wristToMiddleMCPDistance
        )
    }

    private mutating func smooth(_ landmarks: HandLandmarks, at time: Date) -> HandLandmarks {
        var smoothed = landmarks
        for joint in HandJoint.allCases {
            guard let position = landmarks[joint] else { continue }
            smoothed[joint] = filters[joint.rawValue].smooth(position, at: time)
        }
        return smoothed
    }

    /// Vision sometimes cannot tell left from right for a frame, which does not mean the hand changed.
    private mutating func restartFiltersIfHandSwitched(to chirality: HandChirality) {
        guard chirality != .unknown, chirality != trackedChirality else { return }
        if trackedChirality != .unknown {
            filters = filters.map { [unusedFilter] _ in unusedFilter }
        }
        trackedChirality = chirality
    }
}
