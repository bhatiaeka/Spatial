import Foundation

/// The numbers of pointing, as in Section 5 of `PRD-cursor-pointing.md`. Distances are in hand lengths, speeds in hand
/// lengths per second, and ratios as in `FingerExtensionThresholds`.
struct PointingConfig: Sendable {
    /// "At most 0.1 s" allows two missing pictures. The camera takes 0.0335 s for each, so three of them last a little
    /// longer than 0.1 s.
    private static let threePicturesSeconds: TimeInterval = 0.115

    // MARK: Pose (F1)

    /// Below it, the finger often points sideways or forward from the beginning, in a hand that does something else.
    var minIndexRatioToStart = 1.30
    var minIndexRatioToGoOn = 1.22
    /// Moving down tips the finger forward. Its tip then comes as close to the wrist as in a bent finger, but the finger
    /// stays straight.
    var minStraightnessOfTippedFinger = 0.9
    var maxOtherRatioToStart = 1.05
    var maxOtherRatioToGoOn = 1.15
    /// To start, the thumb is near the index knuckle or folded: below the knuckle and hardly to its side.
    var maxThumbToKnuckleToStart = 0.7
    var maxFoldedThumbToSide = 0.4
    var minThumbToFingertipToStart = 0.5
    var minThumbToFingertipToGoOn = 0.3
    /// The thumb is out if it is this far to the side of the index knuckle and also points away from the index finger.
    /// The distance to the fingertip says little, because it also grows when a long finger is stretched. A hand that
    /// turns moves the thumb to the side, but keeps it parallel to the finger.
    var minThumbToSideWhenOut = 0.6
    var minThumbToSideWhenOutWhilePointing = 0.8
    var minDegreesOfThumbOut = 40.0
    /// In frame heights. As low as while zooming.
    var lowestPalmHeight = 0.18
    /// How long a finger may be outside its limits before pointing ends. The cursor stops at once.
    var secondsUntilEnd: TimeInterval = 0.1
    var secondsFingerMayBeHidden: TimeInterval = 0.1

    // MARK: Start (F2, F4, G2)

    var entrySeconds: TimeInterval = 0.15
    /// Right after pointing, so that lifting the finger off and going on feels like one movement.
    var entrySecondsAgain: TimeInterval = 0.06
    var againWithinSeconds: TimeInterval = 1
    /// In recordings, moments inside a scroll that looked like pointing lasted at most 0.13 s.
    var entrySecondsFromOtherGesture: TimeInterval = 0.3
    /// Upward is positive. A hand that is still coming up has not arrived, and a falling one is on its way out.
    var palmSpeedToStart = -0.6...0.3
    /// A picture that looks different does not break the hold if the pose is back this soon.
    var longestGapInHoldSeconds: TimeInterval = 0.08
    var longestPictureGapSeconds = threePicturesSeconds

    // MARK: Following (F6)

    /// Points per hand length: `slow + range / (1 + e^(-steepness (speed - middleSpeed)))`.
    var slowPointsPerHandLength = 140.0
    var pointsPerHandLengthRange = 1260.0
    var steepness = 2.0
    var middleSpeed = 2.3
    /// Quicker than the smoothing of the other gestures, because the eye compares the cursor with the finger.
    var smoothing = OneEuroParameters(minCutoffHz: 2, beta: 20, derivativeCutoffHz: 1)

    // MARK: Tilting (F9)

    /// A hand that points at the camera looks smaller within `tiltWithinSeconds`. One that leans back shrinks slowly.
    var tiltedBelowFraction = 0.85
    var tiltWithinSeconds: TimeInterval = 0.4
    var longestTiltSeconds: TimeInterval = 2.5

    // MARK: Short losses (F10)

    var lossThatStillCountsSeconds = threePicturesSeconds
    var lossThatEndsSeconds: TimeInterval = 0.35

    // MARK: Lifting off (F13)

    var nearlyStillSpeed = 0.4
    /// Keeps a finger that bends in the middle of a stroke from undoing the whole stroke.
    var longestWayBackAfterBendSeconds: TimeInterval = 0.25
    var ratioDropOfBend = 0.05
    var ratioMemorySeconds: TimeInterval = 0.5
    /// A relaxing finger tips forward too, before it bends or the hand falls. A move down lasts longer.
    var longestTipBeforeLettingGoSeconds: TimeInterval = 0.5

    // MARK: Lowering the hand (F14)

    var fallSpeed = 0.6
    var fallSpeedToGoOnBack = 0.4
    var fallMemorySeconds: TimeInterval = 0.15
    /// Aimed moves down stay below it, unless the whole arm moves very fast.
    var fallSpeedThatLowers = 3.5
    var longestFallGapSeconds = threePicturesSeconds
    var lossOfFallingHandSeconds: TimeInterval = 0.1
    var lookBackSeconds: TimeInterval = 1

    // MARK: Another hand (F15)

    /// From one picture to the next. Twice as far if one was skipped.
    var jumpToOtherHand = 0.5

    // MARK: Zooming from pointing (G2, G4, G5)

    /// How long the thumb must be out before closing the fingers zooms out. A thumb that drifts out for a moment must
    /// not shrink the page.
    var zoomOutEntrySeconds: TimeInterval = 0.3
    /// Fingertips this far apart need no longer wait. While only pointing, they hardly ever were.
    var minWideOpenDistance = 1.8
    /// How far the thumb must have come within `thumbMemorySeconds` for a touch to start a zoom.
    var minThumbTravelToTouch = 0.2
    var thumbMemorySeconds: TimeInterval = 1
    /// Fingertips that part this soon after a touch zoom in, even if the touch was too short to start a zoom.
    var openingAfterTouchSeconds: TimeInterval = 0.7

    // MARK: Moving the cursor (F8)

    /// The way of one camera picture is spread over the time until the next one.
    var catchUpSeconds: TimeInterval = 1.0 / 30
    /// How far back the cursor's places are known. A slow drop of the hand takes up to 3 s.
    var placeMemorySeconds: TimeInterval = 10
    /// Right after the app has moved the cursor, macOS can still report an older place.
    var ownPlaceSeconds: TimeInterval = 0.25

    // MARK: The real trackpad (T2)

    var waitAfterRealPointerSeconds: TimeInterval = 1
    /// Movement this short before a press belongs to it.
    var beforePressSeconds: TimeInterval = 0.3
    /// In points. A press that moved the cursor less was only a press, so the finger may go on at once.
    var maxMovementOfPress = 4.0

    // MARK: Movement that macOS drops (S4)

    var blockedCheckIntervalSeconds: TimeInterval = 0.1
    /// macOS reports a place up to six screen refreshes late, which is 0.1 s.
    var longestCursorLagSeconds: TimeInterval = 0.2
    /// In points.
    var maxCursorDeviation = 20.0

    func pointsPerHandLength(at speed: Double) -> Double {
        slowPointsPerHandLength + pointsPerHandLengthRange / (1 + exp(-steepness * (speed - middleSpeed)))
    }
}
