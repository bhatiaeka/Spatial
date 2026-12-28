import Foundation
import simd

/// Turns successive Vision detections into smoothed `HandFrame`s.
///
/// Smoothing runs in frame space, before the wrist becomes the origin, so wrist movement is
/// smoothed too.
struct HandFrameBuilder {
    private struct WristObservation {
        let position: SIMD2<Double>
        let time: Date
    }

    private let unusedFilter: OneEuroFilter
    /// In frame heights per second.
    private let maxWristSpeed: Double
    private var filters: [OneEuroFilter]
    private var trackedChirality = HandChirality.unknown
    private var trackedHandID = 0
    private var lastUnsmoothedWrist: WristObservation?

    init(filterParameters: OneEuroParameters, maximumGapSeconds: TimeInterval, maxWristSpeed: Double) {
        self.maxWristSpeed = maxWristSpeed
        unusedFilter = OneEuroFilter(parameters: filterParameters, maximumGapSeconds: maximumGapSeconds)
        filters = HandJoint.allCases.map { [unusedFilter] _ in unusedFilter }
    }

    /// Returns `nil` when the wrist or middle knuckle is missing.
    mutating func makeFrame(from hand: DetectedHand, aspectRatio: Double, capturedAt: Date) -> HandFrame? {
        restartFiltersIfHandSwitched(to: hand.chirality)

        let unsmoothed = LandmarkNormalizer.frameSpace(fromVision: hand.visionLandmarks, aspectRatio: aspectRatio)
        startNewHandIfWristJumped(in: unsmoothed, at: capturedAt)
        let frameLandmarks = smooth(unsmoothed, at: capturedAt)
        guard let handSpace = LandmarkNormalizer.handSpace(fromFrame: frameLandmarks) else { return nil }
        return HandFrame(
            capturedAt: capturedAt,
            trackedHandID: trackedHandID,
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
            restartFilters()
        }
        trackedChirality = chirality
    }

    /// Compares unsmoothed positions, because smoothing spreads a jump over several frames that each
    /// look like movement. Left and right labels alone would miss some switches and invent others.
    private mutating func startNewHandIfWristJumped(in unsmoothed: HandLandmarks, at time: Date) {
        guard let wrist = unsmoothed[.wrist] else { return }
        defer { lastUnsmoothedWrist = WristObservation(position: wrist, time: time) }
        guard let lastUnsmoothedWrist else { return }
        let reachableDistance = maxWristSpeed * time.timeIntervalSince(lastUnsmoothedWrist.time)
        guard simd_distance(wrist, lastUnsmoothedWrist.position) > reachableDistance else { return }
        trackedHandID += 1
        restartFilters()
    }

    private mutating func restartFilters() {
        filters = filters.map { [unusedFilter] _ in unusedFilter }
    }
}
