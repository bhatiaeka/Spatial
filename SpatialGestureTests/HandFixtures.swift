import Foundation
import simd
import Synchronization

let testStart = Date(timeIntervalSinceReferenceDate: 0)
let testAspectRatio = 16.0 / 9.0

/// Tip-to-wrist distance divided by PIP-to-wrist distance, per finger.
typealias FingerRatios = [Finger: Double]

let twoFingerPose: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 0.8, .little: 0.8]
let fist: FingerRatios = [.index: 0.65, .middle: 0.6, .ring: 0.6, .little: 0.6]
/// The index finger bends when it touches the thumb.
let touchingPinch: FingerRatios = [.index: 1.1, .middle: 0.8, .ring: 0.8, .little: 0.8]
/// The thumb hides the index fingertip, which then looks curled.
let hiddenTipPinch: FingerRatios = [.index: 0.8, .middle: 0.8, .ring: 0.8, .little: 0.8]
let spreadPinch: FingerRatios = [.index: 1.4, .middle: 0.8, .ring: 0.8, .little: 0.8]
let openHand: FingerRatios = [.index: 1.3, .middle: 1.3, .ring: 1.3, .little: 1.3]

/// A hand frame with only the joints the engine reads. `palmFraction` is the middle knuckle's
/// position as a fraction of the mirrored camera frame. Fingers without a ratio are undetected.
/// `isTippedForward` hides the wrist and middle knuckle, as fingers pointing at the camera do.
/// `isIndexKnuckleHidden` leaves only the middle one, as motion blur does.
/// `indexTipOffset` is the index fingertip's height above its knuckle, `indexTipSideOffset` how far it is to the right
/// of it, and `palmRise` the middle knuckle's height above the wrist, all in hand lengths. `middleTipOffset` is both
/// offsets of the middle fingertip. Without it, that one is not seen in the camera frame. `fingertipDistance` is the one
/// between thumb and index finger, also in hand lengths. Without it the thumb is undetected.
func makeHandFrame(
    at secondsFromStart: TimeInterval,
    palmFraction: SIMD2<Double> = SIMD2(0.5, 0.6),
    handScale: Double = 0.2,
    fingerRatios: FingerRatios = [:],
    fingertipDistance: Double? = nil,
    isTippedForward: Bool = false,
    isIndexKnuckleHidden: Bool = false,
    indexTipOffset: Double = 1,
    indexTipSideOffset: Double = 0,
    middleTipOffset: SIMD2<Double>? = nil,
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
    frameLandmarks[.indexTip] = middleMCP + SIMD2(indexTipSideOffset, indexTipOffset) * handScale
    frameLandmarks[.middleTip] = middleTipOffset.map { middleMCP + $0 * handScale }
    return HandFrame(
        capturedAt: testStart.addingTimeInterval(secondsFromStart),
        aspectRatio: testAspectRatio,
        frameLandmarks: frameLandmarks,
        handSpace: isTippedForward ? nil : HandSpace(
            landmarks: makeFingerLandmarks(fingerRatios, fingertipDistance: fingertipDistance),
            wristToMiddleMCPDistance: handScale
        )
    )
}

/// Hand-space landmarks with every detected finger pointing straight up from the wrist.
func makeFingerLandmarks(_ fingerRatios: FingerRatios, fingertipDistance: Double? = nil) -> HandLandmarks {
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
    if let fingertipDistance, let indexTip = landmarks[.indexTip] {
        landmarks[.thumbTip] = indexTip + SIMD2(fingertipDistance, 0)
    }
    return landmarks
}

extension EngineEvent {
    /// A camera picture for scrolling and zooming alone. Pointing never starts from it, because it also needs the
    /// joints before smoothing.
    static func handReading(_ reading: HandReading) -> EngineEvent {
        .picture(CameraPicture(
            reading: reading,
            hostTime: reading.capturedAt.timeIntervalSinceReferenceDate,
            unsmoothed: nil
        ))
    }
}

extension GestureEngine {
    /// For tests of scrolling and zooming.
    init(config: GestureConfig, pageScroller: any PageScrolling, pageZoomer: any PageZooming) {
        self.init(config: config, pageScroller: pageScroller, pageZoomer: pageZoomer, cursor: UnusedCursor())
    }
}

private struct UnusedCursor: CursorMoving {
    let isBlocked = false
    func begin() -> Bool { false }
    func follow(_ movement: SIMD2<Double>, hostTime: TimeInterval) -> Bool { false }
    func goBack(toHostTime: TimeInterval) {}
    func stop() {}
}

/// Records scrolls instead of moving a page.
final class ScrollRecorder: PageScrolling {
    private let movements = Mutex<[PageMovement]>([])
    private let recordedStops = Mutex(0)

    var totalPixels: Double { movements.withLock { $0.reduce(0) { $0 + $1.pixels } } }
    var downwardPixels: Double { totalPixels(along: .vertical) }
    /// Positive when the page revealed what is further to the right.
    var rightwardPixels: Double { totalPixels(along: .horizontal) }
    var fastestGlide: Double { movements.withLock { $0.map(\.glidePixelsPerSecond).max() ?? 0 } }
    /// The one that the page glides along.
    var latestAxis: ScrollAxis? { movements.withLock { $0.last?.axis } }
    var stopCount: Int { recordedStops.withLock { $0 } }

    private func totalPixels(along axis: ScrollAxis) -> Double {
        movements.withLock { $0.filter { $0.axis == axis }.reduce(0) { $0 + $1.pixels } }
    }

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

/// A hand whose thumb and index fingertips are this far apart. The index finger bends below 0.8 hand lengths, as
/// far as in the most bent real pinches.
func makePinchFrame(
    at secondsFromStart: TimeInterval,
    fingertipDistance: Double,
    palmHeight: Double = 0.6
) -> HandFrame {
    makeHandFrame(
        at: secondsFromStart,
        palmFraction: SIMD2(0.5, palmHeight),
        fingerRatios: fingertipDistance < 0.8 ? touchingPinch : spreadPinch,
        fingertipDistance: fingertipDistance
    )
}

/// Records zooms instead of sending them.
final class ZoomRecorder: PageZooming {
    private let movements = Mutex<[ZoomMovement]>([])
    private let recordedStops = Mutex(0)

    /// Without the glides.
    var totalFactor: Double { exp(movements.withLock { $0.reduce(0) { $0 + $1.logFactor } }) }
    var fastestGlide: Double { movements.withLock { $0.map(\.glideLogFactorPerSecond).max() ?? 0 } }
    /// Positive when zooming in, in the order they came.
    var logFactors: [Double] { movements.withLock { $0.map(\.logFactor) } }
    var stopCount: Int { recordedStops.withLock { $0 } }

    func follow(_ movement: ZoomMovement) {
        movements.withLock { $0.append(movement) }
    }

    func forgetMovements() {
        movements.withLock { $0 = [] }
    }

    func stop() {
        recordedStops.withLock { $0 += 1 }
    }
}
