import Foundation

enum HandChirality: Sendable {
    case left, right, unknown
}

/// A hand as Vision reports it: positions in `[0, 1]`, bottom-left origin, not mirrored.
struct DetectedHand: Equatable, Sendable {
    let chirality: HandChirality
    let visionLandmarks: HandLandmarks
}

/// The shape of a hand, wherever it is and however far away.
struct HandSpace: Equatable, Sendable {
    /// Wrist at the origin, 1.0 = wrist-to-middle-knuckle distance.
    let landmarks: HandLandmarks
    /// Relative depth proxy in frame-space units. Larger means closer to the camera.
    let wristToMiddleMCPDistance: Double
}

/// One smoothed hand observation, carried in both coordinate spaces the app uses.
struct HandFrame: Equatable, Sendable {
    let capturedAt: Date
    /// Camera frame width divided by height.
    let aspectRatio: Double
    /// Frame space: mirrored, bottom-left origin, 1.0 = camera frame height on both axes.
    let frameLandmarks: HandLandmarks
    /// `nil` without a reliable wrist and middle knuckle, which is common while the fingers tip forward.
    let handSpace: HandSpace?
}

enum HandReading: Equatable, Sendable {
    case hand(HandFrame)
    case noHand(at: Date)

    var capturedAt: Date {
        switch self {
        case .hand(let frame): frame.capturedAt
        case .noHand(let capturedAt): capturedAt
        }
    }
}
