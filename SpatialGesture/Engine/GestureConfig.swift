import CoreGraphics
import Foundation

/// Every tunable threshold in one place.
struct GestureConfig: Sendable {
    var typingSuppressionSeconds: TimeInterval = 1.5

    /// Fraction of the mirrored camera frame, bottom-left origin: center 70% wide, upper 75% high.
    var activeZone = CGRect(x: 0.15, y: 0.25, width: 0.70, height: 0.75)
    /// Minimum `wristToMiddleMCPDistance`, in frame heights.
    var minActivationHandScale = 0.14
    var activationDwellSeconds: TimeInterval = 0.2
    /// How long `.armed` or a scroll survives without a ready hand, so a flickering detection does not drop it.
    var handLossToleranceSeconds: TimeInterval = 0.1

    var fingerExtension = FingerExtensionThresholds(extendedAboveRatio: 1.15, curledBelowRatio: 1.05)
    /// How long the two-finger pose must be held to start scrolling.
    var scrollEntrySeconds: TimeInterval = 0.15
    /// How long the pose must stay broken to end scrolling, so a flickering landmark does not.
    var scrollExitSeconds: TimeInterval = 0.1
    /// Wrist movement ignored before a scroll moves, in frame heights.
    var scrollDeadzone = 0.008
    /// Scroll speed. A Quartz scroll pixel is one point on screen.
    var scrollPixelsPerFrameHeight = 3000.0

    /// A longer silence from the camera breaks continuity: the hand must arm again and the smoothing starts over.
    /// At 15 FPS, one dropped frame leaves 0.13 s.
    var maxReadingGapSeconds: TimeInterval = 0.2

    var minJointConfidence: Float = 0.3
    /// In frame heights per second, 0.25 per frame at 30 FPS. A wrist that seems faster is another hand
    /// or a bad detection. A fast flick reaches about 4.
    var maxWristSpeed = 7.5
    var smoothing = OneEuroParameters(minCutoffHz: 1.5, beta: 6.0, derivativeCutoffHz: 1.0)

    var idleInferenceFramesPerSecond = 15.0
    var activeInferenceFramesPerSecond = 30.0
}
