import Foundation
import simd
import Synchronization

let testStart = Date(timeIntervalSinceReferenceDate: 0)
let testAspectRatio = 16.0 / 9.0

/// Tip-to-wrist distance divided by PIP-to-wrist distance, per finger.
typealias FingerRatios = [Finger: Double]

let twoFingerPose: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 0.8, .little: 0.8]
let openHand: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 1.3, .little: 1.3]

/// A hand frame with only the joints the engine reads. `palmFraction` is the middle knuckle's
/// position as a fraction of the mirrored camera frame. Fingers without a ratio are undetected.
func makeHandFrame(
    at secondsFromStart: TimeInterval,
    palmFraction: SIMD2<Double> = SIMD2(0.5, 0.6),
    handScale: Double = 0.2,
    fingerRatios: FingerRatios = [:],
    trackedHandID: Int = 0
) -> HandFrame {
    let middleMCP = SIMD2(palmFraction.x * testAspectRatio, palmFraction.y)
    var frameLandmarks = HandLandmarks()
    frameLandmarks[.middleMCP] = middleMCP
    frameLandmarks[.wrist] = middleMCP - SIMD2(0, handScale)
    return HandFrame(
        capturedAt: testStart.addingTimeInterval(secondsFromStart),
        trackedHandID: trackedHandID,
        aspectRatio: testAspectRatio,
        frameLandmarks: frameLandmarks,
        normalizedLandmarks: makeFingerLandmarks(fingerRatios),
        wristToMiddleMCPDistance: handScale
    )
}

/// Hand-space landmarks with every detected finger pointing straight up from the wrist.
func makeFingerLandmarks(_ fingerRatios: FingerRatios) -> HandLandmarks {
    let pipToWristDistance = 1.4
    var landmarks = HandLandmarks()
    landmarks[.wrist] = .zero
    for (finger, ratio) in fingerRatios {
        let (pip, tip): (HandJoint, HandJoint) = switch finger {
        case .index: (.indexPIP, .indexTip)
        case .middle: (.middlePIP, .middleTip)
        case .ring: (.ringPIP, .ringTip)
        case .little: (.littlePIP, .littleTip)
        }
        landmarks[pip] = SIMD2(0, pipToWristDistance)
        landmarks[tip] = SIMD2(0, pipToWristDistance * ratio)
    }
    return landmarks
}

/// Records scrolls instead of sending them to macOS.
final class ScrollRecorder: ScrollInjecting {
    private let recordedPixels = Mutex<[Int32]>([])

    var totalPixels: Int32 { recordedPixels.withLock { $0.reduce(0, +) } }

    func scrollVertically(byPixels pixels: Int32) {
        recordedPixels.withLock { $0.append(pixels) }
    }
}
