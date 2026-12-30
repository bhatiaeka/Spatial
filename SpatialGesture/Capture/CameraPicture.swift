import Foundation

/// One camera picture: the smoothed reading for scrolling and zooming, and what pointing needs beyond it.
struct CameraPicture: Sendable {
    let reading: HandReading
    /// When the camera took it, in seconds of the host clock.
    let hostTime: TimeInterval
    /// Frame space, as in `HandFrame`, before any smoothing. `nil` without a hand.
    let unsmoothed: HandLandmarks?

    var smoothedHand: HandFrame? {
        if case .hand(let frame) = reading { frame } else { nil }
    }
}
