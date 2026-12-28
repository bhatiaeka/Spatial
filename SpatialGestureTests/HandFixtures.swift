import Foundation
import simd
import Synchronization

let testStart = Date(timeIntervalSinceReferenceDate: 0)
let testAspectRatio = 16.0 / 9.0

/// Tip-to-wrist distance divided by PIP-to-wrist distance, per finger.
typealias FingerRatios = [Finger: Double]

let twoFingerPose: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 0.8, .little: 0.8]
let fist: FingerRatios = [.index: 0.8, .middle: 0.8, .ring: 0.8, .little: 0.8]
let openHand: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 1.3, .little: 1.3]

/// A hand frame with only the joints the engine reads. `palmFraction` is the middle knuckle's
/// position as a fraction of the mirrored camera frame. Fingers without a ratio are undetected.
/// `isTippedForward` hides the wrist and middle knuckle, as fingers pointing at the camera do.
/// `isIndexKnuckleHidden` leaves only the middle one, as motion blur does.
/// `indexTipOffset` is the index fingertip's height above its knuckle, and `palmRise` the middle knuckle's
/// above the wrist, both in hand lengths.
func makeHandFrame(
    at secondsFromStart: TimeInterval,
    palmFraction: SIMD2<Double> = SIMD2(0.5, 0.6),
    handScale: Double = 0.2,
    fingerRatios: FingerRatios = [:],
    isTippedForward: Bool = false,
    isIndexKnuckleHidden: Bool = false,
    indexTipOffset: Double = 1,
    palmRise: Double = 1
) -> HandFrame {
    let middleMCP = SIMD2(palmFraction.x * testAspectRatio, palmFraction.y)
    var frameLandmarks = HandLandmarks()
    if !isTippedForward {
        frameLandmarks[.middleMCP] = middleMCP
        frameLandmarks[.wrist] = middleMCP - SIMD2((1 - palmRise * palmRise).squareRoot(), palmRise) * handScale
    }
    if !isIndexKnuckleHidden {
        frameLandmarks[.indexMCP] = middleMCP
    }
    frameLandmarks[.indexTip] = middleMCP + SIMD2(0, indexTipOffset * handScale)
    return HandFrame(
        capturedAt: testStart.addingTimeInterval(secondsFromStart),
        aspectRatio: testAspectRatio,
        frameLandmarks: frameLandmarks,
        handSpace: isTippedForward ? nil : HandSpace(
            landmarks: makeFingerLandmarks(fingerRatios),
            wristToMiddleMCPDistance: handScale
        )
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

/// Records scrolls instead of moving a page.
final class ScrollRecorder: PageScrolling {
    private let movements = Mutex<[PageMovement]>([])
    private let recordedStops = Mutex(0)

    var totalPixels: Double { movements.withLock { $0.reduce(0) { $0 + $1.pixels } } }
    var fastestGlide: Double { movements.withLock { $0.map(\.glidePixelsPerSecond).max() ?? 0 } }
    var stopCount: Int { recordedStops.withLock { $0 } }

    func follow(_ movement: PageMovement) {
        movements.withLock { $0.append(movement) }
    }

    func forgetMovements() {
        movements.withLock { $0 = [] }
    }

    func stop() {
        recordedStops.withLock { $0 += 1 }
    }
}
