import Foundation

enum HandChirality: Sendable {
    case left, right, unknown
}

/// A hand as Vision reports it: positions in `[0, 1]`, bottom-left origin, not mirrored.
struct DetectedHand: Equatable, Sendable {
    let chirality: HandChirality
    let visionLandmarks: HandLandmarks
}

/// One smoothed hand observation, carried in both coordinate spaces the app uses.
struct HandFrame: Equatable, Sendable {
    let capturedAt: Date
    /// Changes when the wrist jumps too far to be the same hand, so the distance is not movement.
    let trackedHandID: Int
    /// Camera frame width divided by height.
    let aspectRatio: Double
    /// Frame space: mirrored, bottom-left origin, 1.0 = camera frame height on both axes.
    let frameLandmarks: HandLandmarks
    /// Hand space: wrist at the origin, 1.0 = wrist-to-middle-knuckle distance.
    let normalizedLandmarks: HandLandmarks
    /// Relative depth proxy in frame-space units. Larger means closer to the camera.
    let wristToMiddleMCPDistance: Double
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
