import Foundation
import simd

let testStart = Date(timeIntervalSinceReferenceDate: 0)
let testAspectRatio = 16.0 / 9.0

/// A hand frame with only the joints the engine reads. `palmFraction` is the middle knuckle's
/// position as a fraction of the mirrored camera frame.
func makeHandFrame(
    at secondsFromStart: TimeInterval,
    palmFraction: SIMD2<Double> = SIMD2(0.5, 0.6),
    handScale: Double = 0.2
) -> HandFrame {
    let middleMCP = SIMD2(palmFraction.x * testAspectRatio, palmFraction.y)
    var frameLandmarks = HandLandmarks()
    frameLandmarks[.middleMCP] = middleMCP
    frameLandmarks[.wrist] = middleMCP - SIMD2(0, handScale)
    return HandFrame(
        capturedAt: testStart.addingTimeInterval(secondsFromStart),
        aspectRatio: testAspectRatio,
        frameLandmarks: frameLandmarks,
        normalizedLandmarks: HandLandmarks(),
        wristToMiddleMCPDistance: handScale
    )
}
