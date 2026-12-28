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
    /// How long `.armed` survives without a usable hand, so a flickering detection does not drop it.
    var handLossToleranceSeconds: TimeInterval = 0.1

    var fingerExtension = FingerExtensionThresholds(extendedAboveRatio: 1.15, curledBelowRatio: 1.05)
    var scroll = ScrollConfig()
    var zoom = ZoomConfig()

    /// A longer silence from the camera breaks continuity: the hand must arm again and the smoothing starts over.
    /// At 15 FPS, one dropped frame leaves 0.13 s.
    var maxReadingGapSeconds: TimeInterval = 0.2
    /// A frame that seems older than this when it is handled means the system clock was set back. Recorded
    /// frames took at most 0.19 s.
    var maxReadingDelaySeconds: TimeInterval = 1.0

    var minJointConfidence: Float = 0.3
    var smoothing = OneEuroParameters(minCutoffHz: 1.5, beta: 6.0, derivativeCutoffHz: 1.0)

    var idleInferenceFramesPerSecond = 15.0
    var activeInferenceFramesPerSecond = 30.0
}

/// Two-finger scrolling, from the pose to the glide.
struct ScrollConfig: Sendable {
    /// How long the two-finger pose must be held to start scrolling.
    var entrySeconds: TimeInterval = 0.15
    /// How long another pose must be seen to end scrolling. Fingers often stay bent between two swipes,
    /// for up to 0.67 s in recordings.
    var exitSeconds: TimeInterval = 0.7
    /// How long scrolling survives without a visible index finger. Fast swipes blur it for up to 0.3 s.
    var handLossToleranceSeconds: TimeInterval = 0.35
    /// How long scrolling goes on without seeing the pose, which is hidden while the fingers tip forward.
    var poseMemorySeconds: TimeInterval = 2.5
    /// A hand that looks smaller than this fraction of its largest size is tipped forward.
    var uprightHandScaleFraction = 0.85
    /// A fingertip this close to the top of the frame, in frame heights, may hide one that is higher.
    var frameTopMargin = 0.05

    /// Fingertip speeds in hand lengths per second. The typical one stands in for a direction not seen yet.
    var typicalSwipeSpeed = 9.5
    /// Slower or shorter moves say nothing about the direction.
    var minComparedSpeed = 4.0
    var minComparedTravel = 0.5
    /// Limits how sure the app gets of the direction, so one swipe about 1.7 times as fast as the latest
    /// move the other way changes it. The estimate is the logarithm of how much faster the fingers go up
    /// than down.
    var maxReadingLean = 0.5
    /// After this many quick moves in a row the user is swiping rapidly, which keeps the direction until a
    /// move takes longer. A rest before a move counts as part of it.
    var minQuickMovesInARow = 2
    var maxQuickMoveSeconds: TimeInterval = 0.25
    /// How much a move down that ends with a hanging hand adds to the estimate limited by `maxReadingLean`. It
    /// is usually the start of a flick up, but less surely so if it already scrolled as a drop.
    var hangingHandLean = 1.5
    var hangingDropLean = 0.9
    /// `FingerPosition.palmRise` at or below this means the hand hangs down from the wrist.
    var hangingPalmRise = 0.1
    /// A fingertip slower than this fraction of the move's top speed has finished the move.
    var restingSpeedFraction = 0.3
    /// The most a swipe scrolls at once when it is recognized late, in hand lengths.
    var maxCatchUpTravel = 1.0
    /// Fingertip travel that starts a swipe or shows that the finger turned around, in hand lengths.
    var swipeTurningDistance = 0.15
    /// In a swipe the knuckle covers at most this fraction of the fingertip's travel. When the whole
    /// hand moves, such as when it is lowered, both travel about equally far.
    var maxKnuckleTravelFraction = 0.5

    /// A Quartz scroll pixel is one point on screen.
    var pixelsPerHandLength = 110.0
    /// Time for the page to catch up with the finger, which hides the steps between camera frames.
    var followSeconds: TimeInterval = 0.1
    /// Time for a glide to slow down to about a third of its speed.
    var glideDecaySeconds: TimeInterval = 0.25
    /// After a swipe this fast, in hand lengths per second, the page glides on at the finger's speed. The
    /// glide's speed grows with the square of the swipe's, so hard swipes go much further than gentle ones.
    var evenGlideSwipeSpeed = 12.0
    /// For a single swipe. A series can glide faster, by up to `maxGlideSeriesGain`.
    var maxGlidePixelsPerSecond = 4000.0
    /// Each swipe that follows another the same way within this time glides faster than the one before.
    var swipeSeriesSeconds: TimeInterval = 0.5
    var glideGainPerSwipeInSeries = 0.35
    var maxGlideSeriesGain = 2.5
    var glideEndPixelsPerSecond = 60.0
}

/// Pinch zooming, from the pose to the page. Fingertip distances are in hand lengths.
struct ZoomConfig: Sendable {
    /// In recordings the index finger reads at least 1.02 in a pinch, mostly 1.04 to 1.19 in a relaxed hand, and at
    /// most 0.83 in a fist.
    var indexExtension = FingerExtensionThresholds(extendedAboveRatio: 1.25, curledBelowRatio: 0.95)
    /// The index finger may be bent up to this distance. Further apart it read at least 1.34 in recordings.
    var maxBentIndexDistance = 0.8
    /// Fingertips this close count as touching. Vision puts touching ones about 0.1 apart.
    var maxTouchingDistance = 0.3
    /// Fingertips this far apart start zooming out. A full spread is about 2.
    var minApartDistance = 1.2
    /// How long the starting position must be held.
    var entrySeconds: TimeInterval = 0.15
    /// How long the pose or the hand must be gone before a new start can choose the other direction.
    var exitSeconds: TimeInterval = 0.2
    /// How long a bent index finger must rest away from the thumb to count as a relaxed hand.
    var relaxedRestSeconds: TimeInterval = 0.5
    /// Movement that starts a zoom or shows that the fingers turned around or no longer rest.
    var turningDistance = 0.15
    /// One full spread about doubles the size.
    var factorPerHandLength = 1.4
    /// Time for the page to catch up with the fingers, which hides the steps between camera frames.
    var followSeconds: TimeInterval = 0.1
}
