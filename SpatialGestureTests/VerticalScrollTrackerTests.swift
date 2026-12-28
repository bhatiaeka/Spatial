import Testing

/// Expected values assume the settings below, set explicitly so tuning the app does not change them.
struct VerticalScrollTrackerTests {
    private var tracker: VerticalScrollTracker

    init() {
        var config = GestureConfig()
        config.scrollDeadzone = 0.008
        config.scrollPixelsPerFrameHeight = 3000
        tracker = VerticalScrollTracker(config: config)
    }

    @Test mutating func theFirstPositionOnlyMarksTheStart() {
        #expect(tracker.pixels(following: hand(wristHeight: 0.7)) == 0)
    }

    @Test mutating func aStillHandDoesNotDrift() {
        let jitter = [0.4, 0.407, 0.395, 0.402, 0.393, 0.406]
        for _ in 0..<50 {
            for wristHeight in jitter {
                #expect(tracker.pixels(following: hand(wristHeight: wristHeight)) == 0)
            }
        }
    }

    /// Every step is far below the deadzone, and the slowest is a fraction of a pixel.
    @Test(arguments: [(0.001, 100), (0.0001, 1000)])
    mutating func slowMovementAddsUp(stepHeight: Double, steps: Int) {
        let upward = scroll(from: 0.4, stepHeight: stepHeight, steps: steps)
        #expect((275...276).contains(upward))
    }

    @Test mutating func movingDownScrollsTheOtherWay() {
        let downward = scroll(from: 0.6, stepHeight: -0.01, steps: 10)
        #expect((-276 ... -275).contains(downward))
    }

    @Test mutating func turningAroundCrossesTheDeadzoneOnBothSides() {
        _ = scroll(from: 0.4, stepHeight: 0.01, steps: 10)
        #expect(tracker.pixels(following: hand(wristHeight: 0.485)) == 0)

        let downward = tracker.pixels(following: hand(wristHeight: 0.4))
        #expect((-253 ... -251).contains(downward))
    }

    @Test mutating func anotherHandStartsFromItsOwnPosition() {
        _ = scroll(from: 0.4, stepHeight: 0.01, steps: 5)

        #expect(tracker.pixels(following: hand(wristHeight: 0.6, trackedHandID: 1)) == 0)
        #expect((125...126).contains(tracker.pixels(following: hand(wristHeight: 0.65, trackedHandID: 1))))
    }

    private mutating func scroll(from start: Double, stepHeight: Double, steps: Int) -> Int32 {
        (0...steps).reduce(0) { total, step in
            total + tracker.pixels(following: hand(wristHeight: start + Double(step) * stepHeight))
        }
    }

    private func hand(wristHeight: Double, trackedHandID: Int = 0) -> HandFrame {
        let handScale = 0.2
        return makeHandFrame(
            at: 0,
            palmFraction: SIMD2(0.5, wristHeight + handScale),
            handScale: handScale,
            trackedHandID: trackedHandID
        )
    }
}
