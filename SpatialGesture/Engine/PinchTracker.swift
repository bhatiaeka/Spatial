import Foundation

/// How far a camera frame's movement of the fingertips zooms.
struct PinchProgress: Equatable, Sendable {
    /// In hand lengths, positive for zooming in.
    var distance = 0.0
    /// In hand lengths per second, never negative.
    var speed = 0.0
    /// How many strokes the same way came right before this one.
    var earlierStrokesInSeries = 0
}

/// Turns the distance between thumb and index finger into zoom strokes.
///
/// Every stroke comes with a move back that must not zoom, so strokes go the way of the first one, until the user pulls
/// to zoom out. After a long rest the fingers may go either way.
struct PinchTracker: Sendable {
    enum Direction: Double {
        case zoomIn = 1
        case zoomOut = -1

        var opposite: Direction { self == .zoomIn ? .zoomOut : .zoomIn }
    }

    /// Distances between the fingertips, in hand lengths.
    private enum Stroke {
        case zooming(Direction, furthest: Double)
        case returning(Direction, nearest: Double)
        case resting(at: Double)
    }

    private let config: ZoomConfig
    private var stroke: Stroke
    private var rest: (since: Date, distance: Double)
    private var recentDistances: [(time: Date, position: Double)] = []
    private var latestStroke: (direction: Direction, startedAt: Date)?
    private var earlierStrokesInSeries = 0

    init(config: ZoomConfig, direction: Direction, startingDistance: Double, at time: Date) {
        self.config = config
        let startingDistance = max(startingDistance, config.maxTouchingDistance)
        stroke = .returning(direction, nearest: startingDistance)
        rest = (time, startingDistance)
    }

    /// A pull that ends a move back changes the direction, and that whole move then counts.
    mutating func progress(
        movingTo measuredDistance: Double,
        endingPull pull: ZoomOutPullDetector.Pull? = nil,
        at time: Date
    ) -> PinchProgress {
        // Fingertips that touch hide each other, so the distance between them jumps around.
        let distance = max(measuredDistance, config.maxTouchingDistance)
        recentDistances = (recentDistances + [(time, distance)]).suffix(RecentSpeed.sampleCount)
        if let pull, isZoomingIn {
            let (_, travel) = startStroke(.zoomOut, from: pull.startingDistance, to: distance, at: time)
            return PinchProgress(distance: travel, speed: pull.speed, earlierStrokesInSeries: earlierStrokesInSeries)
        }
        let movement = extendStroke(to: distance, at: time)
        updateRest(at: distance, time: time)
        guard let (direction, travel) = movement else { return PinchProgress() }
        return PinchProgress(
            distance: travel,
            speed: RecentSpeed.measure(recentDistances, towards: direction.rawValue),
            earlierStrokesInSeries: earlierStrokesInSeries
        )
    }

    private var isZoomingIn: Bool {
        switch stroke {
        case .zooming(.zoomIn, _), .returning(.zoomIn, _): true
        case .zooming(.zoomOut, _), .returning(.zoomOut, _), .resting: false
        }
    }

    /// Only going further than before counts, so an unsteady hand held still does not creep.
    private mutating func extendStroke(to distance: Double, at time: Date) -> (Direction, travel: Double)? {
        switch stroke {
        case .zooming(let direction, let furthest):
            let progress = (distance - furthest) * direction.rawValue
            if progress > 0 {
                stroke = .zooming(direction, furthest: distance)
                return (direction, distance - furthest)
            }
            guard progress <= -config.turningDistance else { return nil }
            if hasRested(at: time) {
                return startStroke(direction.opposite, from: furthest, to: distance, at: time)
            }
            stroke = .returning(direction, nearest: distance)
        case .returning(let direction, let nearest):
            let progress = (distance - nearest) * direction.rawValue
            if progress < 0 {
                stroke = .returning(direction, nearest: distance)
            } else if progress >= config.turningDistance {
                return startStroke(direction, from: nearest, to: distance, at: time)
            }
        case .resting(let restingDistance):
            guard abs(distance - restingDistance) >= config.turningDistance else { return nil }
            let direction = distance > restingDistance ? Direction.zoomIn : .zoomOut
            return startStroke(direction, from: restingDistance, to: distance, at: time)
        }
        return nil
    }

    private mutating func startStroke(
        _ direction: Direction,
        from start: Double,
        to distance: Double,
        at time: Date
    ) -> (Direction, travel: Double) {
        if let latestStroke, latestStroke.direction == direction,
           time.timeIntervalSince(latestStroke.startedAt) <= config.strokeSeriesSeconds {
            earlierStrokesInSeries += 1
        } else {
            earlierStrokesInSeries = 0
        }
        latestStroke = (direction, time)
        stroke = .zooming(direction, furthest: distance)
        rest = (time, distance)
        return (direction, distance - start)
    }

    private mutating func updateRest(at distance: Double, time: Date) {
        if abs(distance - rest.distance) >= config.turningDistance {
            rest = (time, distance)
        }
        guard case .returning(let direction, _) = stroke, !isStart(of: direction, distance), hasRested(at: time) else {
            return
        }
        stroke = .resting(at: distance)
    }

    private func hasRested(at time: Date) -> Bool {
        time.timeIntervalSince(rest.since) >= config.restSeconds
    }

    /// Fingers that wait there are ready for another stroke the same way.
    private func isStart(of direction: Direction, _ distance: Double) -> Bool {
        switch direction {
        case .zoomIn: distance <= config.maxTouchingDistance
        case .zoomOut: distance >= config.minApartDistance
        }
    }
}
