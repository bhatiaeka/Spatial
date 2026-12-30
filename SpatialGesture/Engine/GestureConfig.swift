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
    var pointing = PointingConfig()
    var clicking = KnuckleTapConfig()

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
    /// The same while zooming or pointing, when the hand is already in use. In recordings the first swipe after a zoom
    /// came 0.07 s after the pose.
    var entrySecondsWhileInUse: TimeInterval = 0.06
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

    var sideways = SidewaysSwipeConfig()
}

/// Swipes to the left and right. Distances are in hand lengths, speeds in hand lengths per second.
struct SidewaysSwipeConfig: Sendable {
    /// How much of the latest movement has to look like a swipe.
    var strokeSeconds: TimeInterval = 0.2
    /// The fastest part of a stroke can hide the hand for this long.
    var maxSecondsHidden: TimeInterval = 0.35
    /// A longer time between two camera frames that show the hand counts as this much of a stroke.
    var longestStepSeconds: TimeInterval = 0.07
    /// The same where the speed on `setOffTravel` and the one for `minSpeed` are measured.
    var longestStepSecondsForSetOff: TimeInterval = 0.12
    /// How far the fingertip must have gone within `strokeSeconds`, so that a move that has slowed down since cannot
    /// become a swipe.
    var minTravel = 0.5
    /// Also what a swipe up or down needs to take over from one that is still moving to the side.
    var minSpeed = 6.0
    /// How far the fingertip must go to swipe. The speed on this part of a move tells a swipe from a move that gets the
    /// hand ready or brings it back.
    var setOffTravel = 0.7
    /// Stands in for a move the other way while there is none to compare to.
    var typicalSetOffSpeed = 8.0
    /// Limits how sure the app gets of the direction, so that one clear swipe the other way changes it.
    var maxDirectionLean = 0.5
    /// Moves that set off about equally fast leave the direction undecided.
    var undecidedDirectionLean = 0.2
    /// After a longer rest the next swipe may go either way.
    var directionMemorySeconds: TimeInterval = 0.5
    /// Where the palm may go while one swipe follows another, as `GestureConfig.activeZone`. In recordings it sank as
    /// low as 0.03.
    var activeZone = CGRect(x: 0.15, y: 0, width: 0.70, height: 1)
    var maxSecondsBetweenSwipes: TimeInterval = 1.5
    /// How long the index finger may be out of sight in that time. In recordings a hand turned to the right hid it for
    /// up to 0.6 s.
    var handLossToleranceSeconds: TimeInterval = 0.8
    /// How much of the index fingertip's way the middle fingertip must have been in sight to show that the two do not
    /// move together. In recordings it was lost after less than a third of the way in swipes that were missed.
    var minTravelFractionWithBothFingertips = 0.5
    /// How much further the fingertip must have moved to the side than up or down within this time.
    var minSidewaysRatio = 1.2
    var upOrDownSeconds: TimeInterval = 0.4
    /// How long after a swipe the fingers may still rise or sink a little without scrolling up or down.
    var returnSeconds: TimeInterval = 1.0
}

/// Pinch zooming, from the pose to the page. Fingertip distances are in hand lengths.
struct ZoomConfig: Sendable {
    /// In recordings the index finger reads at least 1.02 in a pinch, unless the thumb hides its tip, mostly 1.04 to
    /// 1.19 in a relaxed hand, and at most 0.83 in a fist.
    var indexExtension = FingerExtensionThresholds(extendedAboveRatio: 1.25, curledBelowRatio: 0.95)
    /// While zooming, an index finger curled more than this makes a fist. A looser one looks like touching fingertips,
    /// which looked like a fist for at most 0.37 s in recordings.
    var maxFistIndexRatio = 0.75
    /// Near the thumb, a middle finger less curled than this is opening into another pose. It read at most 0.88 while
    /// the fingers spread to zoom in.
    var maxCurledMiddleRatio = 0.9
    /// The index finger may be bent up to this distance. Further apart it read at least 1.34 in recordings.
    var maxBentIndexDistance = 0.8
    /// Fingertips this close count as touching. Vision puts touching ones about 0.1 apart, but loses track of hidden
    /// ones.
    var maxTouchingDistance = 0.3
    /// Fingertips must come this close at least once to start zooming in. Touching ones came within 0.13 in
    /// recordings, and those of a fist that opened into the two-finger pose only within 0.19.
    var maxClosestTouchDistance = 0.17
    /// Fingertips this far apart start zooming out if the thumb is out to the side, too. A full spread is about 2.
    var minApartDistance = 1.2
    /// How long the starting position must be held. In recordings a touch right after a scroll lasted only 0.13 s,
    /// while 0.1 s let bent fingers interrupt a scroll.
    var entrySeconds: TimeInterval = 0.12
    /// Fingers that were apart before the hand was armed, and touch within this time, closed to zoom out. In recordings
    /// they touched twice, 0.1 and 0.5 s later.
    var earlyCloseSeconds: TimeInterval = 1
    /// How long they must then touch to zoom in after all. In recordings they touched for 0.2 s.
    var entrySecondsAfterEarlyClose: TimeInterval = 0.35
    /// Where the hand may go while zooming, as `GestureConfig.activeZone`. In recordings it sank as low as 0.2.
    var activeZone = CGRect(x: 0.15, y: 0.18, width: 0.70, height: 0.82)
    /// How long the pose or the hand must be gone to end zooming. Fast moves blur the fingertips, and in recordings
    /// the user lowered the hand for 0.5 s to change the direction.
    var exitSeconds: TimeInterval = 0.5
    /// How long an open hand must be seen to end zooming, so the direction can change quickly. Between two strokes the
    /// same way, the hand opened for up to 0.17 s in recordings, but then went back to the same start.
    var openHandSeconds: TimeInterval = 0.15
    /// How long the fingertips must rest for the next move to zoom whichever way it goes. In recordings, fingers
    /// rested for up to 1.8 s before a move back that must not zoom.
    var restSeconds: TimeInterval = 2.5
    /// How long a fist, or a bent index finger away from the thumb, must rest to count as a relaxed hand.
    var relaxedRestSeconds: TimeInterval = 0.5
    /// Fingers that close at this speed, in hand lengths per second, while the palm rises this far, in hand lengths,
    /// pull to zoom out. In recordings the palm rose by 0.29 to 0.87 in most pulls, and by at most 0.24 in other moves
    /// back this fast after zooming in.
    var minPullSpeed = 13.0
    var minPullRise = 0.28
    /// How long before the fingers close the palm may start to rise.
    var pullLeadSeconds: TimeInterval = 0.2
    /// How long the palm may go on rising after the fingertips touch.
    var pullEndSeconds: TimeInterval = 0.13
    /// Longer than any pull.
    var pullMemorySeconds: TimeInterval = 0.5
    /// Movement that starts a zoom or shows that the fingers turned around or no longer rest.
    var turningDistance = 0.15
    /// The natural logarithm of the factor. A slow full spread of 2 hand lengths about doubles the size.
    var logFactorPerHandLength = 0.336
    /// Time for the page to catch up with the fingers, which hides the steps between camera frames.
    var followSeconds: TimeInterval = 0.1
    /// Time for a glide to slow down to about a third of its speed.
    var glideDecaySeconds: TimeInterval = 0.25
    /// After a stroke this fast, in hand lengths per second, the zoom glides on at the fingers' speed. As with
    /// scrolling, the glide's speed grows with the square of the stroke's.
    var evenGlideStrokeSpeed = 12.0
    /// In hand lengths per second, for a single stroke. A series can glide faster, by up to `maxGlideSeriesGain`.
    var maxGlideSpeed = 6.0
    /// Each stroke that follows another the same way within this time glides faster than the one before.
    var strokeSeriesSeconds: TimeInterval = 1.0
    var glideGainPerStrokeInSeries = 0.25
    var maxGlideSeriesGain = 1.5
    /// A glide slower than this is too slow to see.
    var glideEndLogFactorPerSecond = 0.05
    /// Strokes with a shorter rest of the page between them are one zoom for the app in front.
    var secondsAtRestBeforeEnd: TimeInterval = 0.5
}
