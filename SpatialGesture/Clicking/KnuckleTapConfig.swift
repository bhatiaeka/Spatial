import Foundation

/// The numbers of clicking, as in Section 3 of `PRD-hand-clicking.md`. Distances are in hand lengths, speeds in hand
/// lengths per second.
struct KnuckleTapConfig: Sendable {
    // MARK: Closing and opening (K1)

    /// How much closer the thumb tip comes to the index knuckle. How close it gets in the end says little, because that
    /// differs too much by place on the screen.
    var minClosing = 0.18
    var minClosingSpeed = 1.5
    /// How far the thumb leaves the knuckle again.
    var minOpening = 0.12
    /// Counted from the moment in which the thumb was closest.
    var maxSecondsUntilOpen: TimeInterval = 0.5
    /// Counted from the start of the closing.
    var maxSeconds: TimeInterval = 0.9
    /// Between the start of the closing and the moment in which it is fast enough.
    var maxSecondsToGetFast: TimeInterval = 0.35
    /// A tap that never gets this fast also has to bounce. That tells it from a thumb that is only put somewhere else.
    var minSpeedWithoutBounce = 2.5
    var maxSecondsToCloseForBounce: TimeInterval = 0.5
    var maxSecondsUntilOpenForBounce: TimeInterval = 0.14

    // MARK: The hand (K1)

    /// For this long before the closing, the hand has to point with a calm fingertip.
    var secondsBefore: TimeInterval = 0.3
    var maxFingertipSpeedBefore = 1.5
    /// While the thumb closes.
    var maxFingertipTravel = 0.2
    /// Until the thumb is open again.
    var maxPalmTravel = 0.2
    /// As in `FingerExtensionThresholds`.
    var minIndexRatio = 1.25

    // MARK: Measuring

    /// Longer than the longest tap and what counts before it.
    var memorySeconds: TimeInterval = 2
    var handLengthMemorySeconds: TimeInterval = 1
    /// Speeds are taken over several pictures, because the noise of a single step looks like movement. The time limits
    /// leave room for a camera that gives only 15 pictures per second.
    var picturesPerClosingSpeed = 2
    var longestClosingSpeedSeconds: TimeInterval = 0.15
    var picturesPerFingertipSpeed = 3
    var longestFingertipSpeedSeconds: TimeInterval = 0.25
    /// A resting thumb seems to move by this much between two pictures.
    var restingThumbNoise = 0.005

    // MARK: When and where it clicks (K2, K3, K5, K7)

    /// For this long before the closing, the page has to rest.
    var secondsAfterScrollOrZoom: TimeInterval = 1
    /// The click belongs to the last picture before the thumb had come this much closer. From then on it drags the
    /// fingertip along.
    var closingAtClickPlace = 0.03
    /// Shorter than between two taps on purpose, which come about 0.6 s apart.
    var secondsBetweenClicks: TimeInterval = 0.4
    /// Counted from the last picture of the tap. If the Mac hangs for longer, the click would come as a surprise.
    /// Normally it takes about 0.1 s.
    var longestSecondsUntilClick: TimeInterval = 0.5
}
