import Foundation

/// Swipes a fingertip past a tracker and reports what scrolls. Positions are in hand lengths, one per
/// camera frame at 30 FPS. It sets the limits the tests depend on, so tuning the app does not change them.
struct SimulatedFinger {
    static let frameInterval = 1.0 / 30.0
    static let swipeLength = 2.4

    private var tracker: FingerSwipeTracker
    private var time = testStart
    private var tipHeight = 4.0
    private var knuckleHeight = 3.0
    /// Of the frames that scrolled, in hand lengths per second.
    private(set) var topScrollSpeed = 0.0
    private(set) var earlierSwipesInSeries = 0

    init() {
        var config = GestureConfig()
        config.typicalSwipeSpeed = 10
        config.minComparedSpeed = 4
        config.minComparedTravel = 0.5
        config.maxReadingLean = 0.5
        config.minQuickMovesInARow = 2
        config.maxQuickMoveSeconds = 0.25
        config.swipeSeriesSeconds = 0.5
        config.hangingHandLean = 1.5
        config.hangingDropLean = 0.9
        config.hangingPalmRise = 0.1
        config.restingSpeedFraction = 0.3
        config.maxCatchUpTravel = 1
        config.swipeTurningDistance = 0.15
        config.maxKnuckleTravelFraction = 0.5
        tracker = FingerSwipeTracker(config: config)
    }

    mutating func skipFrames(_ count: Int) {
        time += Double(count) * Self.frameInterval
    }

    mutating func startReadingOnRapidly() {
        _ = dip()
        _ = flick()
        for _ in 0..<2 {
            _ = swing(by: -Self.swipeLength, frames: 6)
            _ = swing(by: Self.swipeLength, frames: 4)
        }
    }

    mutating func swing(by travel: Double, frames: Int) -> Double {
        move(by: travel, frames: frames, restFrames: 0)
    }

    mutating func drop() -> Double {
        move(by: -Self.swipeLength, frames: 4, palmRise: 0.6)
    }

    mutating func moveBackUp() -> Double {
        move(by: Self.swipeLength, frames: 9)
    }

    mutating func dip() -> Double {
        move(by: -Self.swipeLength, frames: 9, palmRise: 0.3)
    }

    mutating func flick() -> Double {
        move(by: Self.swipeLength, frames: 4)
    }

    /// Moves the fingertip evenly, rests, and returns the distance scrolled. The first call also shows
    /// where the finger starts.
    mutating func move(
        by travel: Double,
        frames: Int,
        palmRise: Double? = 1,
        knuckleShare: Double = 0.2,
        restFrames: Int = 3
    ) -> Double {
        var scrolled = time == testStart ? show(palmRise: 1) : 0
        for _ in 0..<frames {
            tipHeight += travel / Double(frames)
            knuckleHeight += travel / Double(frames) * knuckleShare
            scrolled += show(palmRise: palmRise)
        }
        for _ in 0..<restFrames {
            scrolled += show(palmRise: palmRise)
        }
        return scrolled
    }

    private mutating func show(palmRise: Double?) -> Double {
        time += Self.frameInterval
        let progress = tracker.swipeProgress(movingTo: FingerPosition(
            time: time,
            tipHeight: tipHeight,
            knuckleHeight: knuckleHeight,
            palmRise: palmRise
        ))
        if progress.distance != 0 {
            topScrollSpeed = max(topScrollSpeed, progress.speed)
            earlierSwipesInSeries = progress.earlierSwipesInSeries
        }
        return progress.distance
    }
}
