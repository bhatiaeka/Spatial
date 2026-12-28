import Foundation
import Testing

/// Strokes one after another within the zoom pose. Camera frames arrive at 30 FPS. Distances are sums of powers of
/// two, so moves end exactly where they should.
struct PinchTrackerTests {
    private static let touching = 0.25
    private static let apart = 2.25

    private var config = ZoomConfig()

    init() {
        config.maxTouchingDistance = Self.touching
        config.minApartDistance = 1.25
        config.turningDistance = 0.15
        config.restSeconds = 2.5
        config.strokeSeriesSeconds = 1
    }

    /// However long the user looks at the page between two strokes.
    @Test(arguments: [(touching, apart), (apart, touching)], [0, 10, 60])
    func aSeriesKeepsItsDirection(ends: (start: Double, end: Double), waitingFrames: Int) {
        var strokes = SimulatedStrokes(config: config, startingAt: ends.start)
        for _ in 0..<5 {
            expect(strokes.move(to: ends.end, frames: 6).distance, equals: ends.end - ends.start)
            strokes.rest(frames: waitingFrames)
            #expect(strokes.move(to: ends.start, frames: 6).distance == 0)
            strokes.rest(frames: waitingFrames)
        }
    }

    @Test(arguments: [(touching, apart), (apart, touching), (touching, 1.0), (apart, 1.0)], [6, 30, 90])
    func afterALongRestTheFingersMayZoomTheOtherWay(ends: (start: Double, end: Double), frames: Int) {
        var strokes = SimulatedStrokes(config: config, startingAt: ends.start)
        strokes.move(to: ends.end, frames: 6)
        strokes.rest(frames: 76)

        expect(strokes.move(to: ends.start, frames: frames).distance, equals: ends.start - ends.end)
    }

    @Test func movementWhileTouchingDoesNotZoom() {
        var strokes = SimulatedStrokes(config: config, startingAt: Self.touching)
        for _ in 0..<5 {
            #expect(strokes.move(to: 0, frames: 2).distance == 0)
            #expect(strokes.move(to: Self.touching, frames: 1).distance == 0)
        }
    }

    @Test(arguments: [1.5, touching])
    func aLongRestOnTheWayBackLetsTheFingersGoEitherWay(end: Double) {
        var strokes = SimulatedStrokes(config: config, startingAt: Self.touching)
        strokes.move(to: Self.apart, frames: 6)
        strokes.move(to: 1, frames: 4)
        strokes.rest(frames: 76)

        expect(strokes.move(to: end, frames: 5).distance, equals: end - 1)
    }

    /// Spreading a little wider before closing must not count as zooming in.
    @Test func aLongRestApartKeepsZoomingOut() {
        var strokes = SimulatedStrokes(config: config, startingAt: Self.apart)
        strokes.move(to: Self.touching, frames: 6)
        strokes.move(to: 1.75, frames: 5)
        strokes.rest(frames: 76)
        #expect(strokes.move(to: 2, frames: 4).distance == 0)

        expect(strokes.move(to: Self.touching, frames: 6).distance, equals: -1.75)
    }

    @Test func anUnsteadyRestIsStillARest() {
        var strokes = SimulatedStrokes(config: config, startingAt: Self.touching)
        strokes.move(to: 1.5, frames: 6)
        for _ in 0..<38 {
            strokes.move(to: 1.44, frames: 1)
            strokes.move(to: 1.5, frames: 1)
        }

        expect(strokes.move(to: 0.5, frames: 5).distance, equals: -1)
    }

    @Test(arguments: [(touching, apart), (apart, touching)])
    func strokesTheSameWayInQuickSuccessionFormASeries(start: Double, end: Double) {
        var strokes = SimulatedStrokes(config: config, startingAt: start)
        for earlierStrokes in 0..<4 {
            #expect(strokes.move(to: end, frames: 5).earlierStrokesInSeries == earlierStrokes)
            strokes.move(to: start, frames: 5)
        }
        strokes.rest(frames: 30)

        #expect(strokes.move(to: end, frames: 5).earlierStrokesInSeries == 0)
    }

    @Test func aStrokeTheOtherWayStartsANewSeries() {
        var strokes = SimulatedStrokes(config: config, startingAt: Self.touching)
        strokes.move(to: Self.apart, frames: 5)
        strokes.move(to: Self.touching, frames: 4)
        strokes.move(to: Self.apart, frames: 5)
        strokes.rest(frames: 76)

        #expect(strokes.move(to: Self.touching, frames: 5).earlierStrokesInSeries == 0)
    }

    @Test(arguments: [(touching, apart), (apart, touching)])
    func theSpeedIsTheFingers(start: Double, end: Double) {
        var strokes = SimulatedStrokes(config: config, startingAt: start)

        expect(strokes.move(to: end, frames: 10).speed, equals: 6)
    }

    private func expect(_ value: Double, equals expected: Double, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(abs(value - expected) < 0.001, sourceLocation: sourceLocation)
    }
}

private struct SimulatedStrokes {
    private var tracker: PinchTracker
    private var distance: Double
    private var frameCount = 0

    init(config: ZoomConfig, startingAt distance: Double) {
        self.distance = distance
        tracker = PinchTracker(
            config: config,
            direction: distance <= config.maxTouchingDistance ? .zoomIn : .zoomOut,
            startingDistance: distance,
            at: testStart
        )
    }

    /// Returns the distance of the whole move, and the speed and series of its last frame.
    @discardableResult
    mutating func move(to end: Double, frames: Int) -> PinchProgress {
        let start = distance
        var total = PinchProgress()
        for frame in 1...frames {
            distance = start + (end - start) * Double(frame) / Double(frames)
            let progress = update()
            total.distance += progress.distance
            total.speed = progress.speed
            total.earlierStrokesInSeries = progress.earlierStrokesInSeries
        }
        return total
    }

    mutating func rest(frames: Int) {
        for _ in 0..<frames { _ = update() }
    }

    private mutating func update() -> PinchProgress {
        frameCount += 1
        return tracker.progress(movingTo: distance, at: testStart.addingTimeInterval(Double(frameCount) / 30))
    }
}
