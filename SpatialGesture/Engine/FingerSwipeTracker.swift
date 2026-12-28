import Foundation

struct FingerPosition: Sendable {
    let time: Date
    /// Heights in hand lengths from the bottom of the camera frame.
    let tipHeight: Double
    let knuckleHeight: Double
    /// How far the middle knuckle is above the wrist, in hand lengths: 1 for an upright palm, negative
    /// when the hand hangs down. `nil` while the camera cannot see both.
    let palmRise: Double?
}

/// What a camera frame adds to a swipe.
struct SwipeProgress: Equatable, Sendable {
    /// In hand lengths, positive for a swipe up.
    var distance = 0.0
    /// In hand lengths per second, never negative. A swipe that is recognized late reports its top speed.
    var speed = 0.0
    /// How many swipes the same way came right before this one.
    var earlierSwipesInSeries = 0
}

/// Turns index finger swipes into scroll distance.
///
/// Every swipe comes with a move the other way that must not scroll, and one swipe on its own often looks
/// like moving back. Swipes are usually the faster of the two, so every move adjusts an estimate of which
/// way the user is scrolling, and only moves that way scroll.
struct FingerSwipeTracker: Sendable {
    private enum Direction: Double {
        case up = 1
        case down = -1

        var opposite: Direction { self == .up ? .down : .up }
    }

    /// A fingertip move in one direction, from one turn to the next.
    private struct Move {
        let direction: Direction
        let start: FingerPosition
        var furthest: FingerPosition
        var topSpeed = 0.0
        var lowestPalmRise: Double?
        var isSwipe = false

        init(_ direction: Direction, from start: FingerPosition) {
            self.direction = direction
            self.start = start
            furthest = start
        }

        /// Includes a rest before the move.
        var duration: TimeInterval { furthest.time.timeIntervalSince(start.time) }
        var travel: Double { (furthest.tipHeight - start.tipHeight) * direction.rawValue }
    }

    private let config: GestureConfig
    /// Positive while the user seems to be reading on with flicks up, negative while going back with drops.
    /// `nil` until a move has shown it.
    private var readingLean: Double?
    private var latestUpSpeed: Double
    private var latestDownSpeed: Double
    private var quickMovesInARow = 0
    private var latestSwipe: (direction: Direction, recognizedAt: Date)?
    private var earlierSwipesInSeries = 0
    private var recentPositions: [FingerPosition] = []
    private var move: Move?

    init(config: GestureConfig) {
        self.config = config
        latestUpSpeed = config.typicalSwipeSpeed
        latestDownSpeed = config.typicalSwipeSpeed
    }

    mutating func swipeProgress(movingTo position: FingerPosition) -> SwipeProgress {
        recentPositions = (recentPositions + [position]).suffix(3)
        // The pose is made with the fingers up, so the first move is down.
        var move = self.move ?? Move(.down, from: position)
        var progress = extend(&move, to: position)
        if hasTurned(position, from: move) {
            learn(from: move)
            move = Move(move.direction.opposite, from: move.furthest)
            // A first drop may be recognized only now, so its progress is kept until the new move scrolls.
            let next = extend(&move, to: position)
            if next.distance != 0 { progress = next }
        }
        self.move = move
        return progress
    }

    private mutating func extend(_ move: inout Move, to position: FingerPosition) -> SwipeProgress {
        if let palmRise = position.palmRise {
            move.lowestPalmRise = min(move.lowestPalmRise ?? palmRise, palmRise)
        }
        var speed = recentSpeed(in: move.direction)
        move.topSpeed = max(move.topSpeed, speed)

        var newTravel = 0.0
        let step = (position.tipHeight - move.furthest.tipHeight) * move.direction.rawValue
        if step > 0 {
            newTravel = isLedByFingertip(from: move.furthest, to: position) ? step : 0
            move.furthest = position
        }
        if !move.isSwipe {
            let isResting = speed < move.topSpeed * config.restingSpeedFraction
            let isFinished = isResting && (isPalmSettled || hasTurned(position, from: move))
            move.isSwipe = isSwipe(move, isFinished: isFinished)
            guard move.isSwipe else { return SwipeProgress() }
            extendSeries(with: move.direction, at: position.time)
            newTravel = min(move.travel, config.maxCatchUpTravel)
            speed = move.topSpeed
        }
        return SwipeProgress(
            distance: newTravel * move.direction.rawValue,
            speed: speed,
            earlierSwipesInSeries: earlierSwipesInSeries
        )
    }

    private mutating func extendSeries(with direction: Direction, at time: Date) {
        if let latestSwipe, latestSwipe.direction == direction,
           time.timeIntervalSince(latestSwipe.recognizedAt) <= config.swipeSeriesSeconds {
            earlierSwipesInSeries += 1
        } else {
            earlierSwipesInSeries = 0
        }
        latestSwipe = (direction, time)
    }

    private func hasTurned(_ position: FingerPosition, from move: Move) -> Bool {
        (move.furthest.tipHeight - position.tipHeight) * move.direction.rawValue >= config.swipeTurningDistance
    }

    /// The palm goes on tipping for a moment after the fingertip has stopped.
    private var isPalmSettled: Bool {
        let palmRises = recentPositions.suffix(2).compactMap(\.palmRise)
        return palmRises.count == 2 && palmRises[1] >= palmRises[0]
    }

    private func isSwipe(_ move: Move, isFinished: Bool) -> Bool {
        guard move.travel >= config.swipeTurningDistance,
              isLedByFingertip(from: move.start, to: move.furthest) else { return false }
        // With nothing to compare it to, a drop differs from the dip before a flick only at its end.
        if readingLean == nil, move.direction == .down, !isFinished { return false }
        return readingLean(after: move) * move.direction.rawValue > 0
    }

    private mutating func learn(from move: Move) {
        guard move.travel >= config.minComparedTravel, isLedByFingertip(from: move.start, to: move.furthest) else {
            quickMovesInARow = 0
            return
        }
        // Motion blur can leave too few positions to measure the speed.
        if move.topSpeed >= config.minComparedSpeed {
            readingLean = readingLean(after: move)
            switch move.direction {
            case .up: latestUpSpeed = move.topSpeed
            case .down: latestDownSpeed = move.topSpeed
            }
        }
        quickMovesInARow = move.duration <= config.maxQuickMoveSeconds ? quickMovesInARow + 1 : 0
    }

    private func readingLean(after move: Move) -> Double {
        if let readingLean, isPartOfRapidSwiping(move) { return readingLean }
        let upSpeed = move.direction == .up ? move.topSpeed : latestUpSpeed
        let downSpeed = move.direction == .down ? move.topSpeed : latestDownSpeed
        // A speed of 0 makes the logarithm infinite, against this move. So a fingertip misplaced in one frame,
        // which takes no two steps the same way, is not a swipe.
        var lean = (readingLean ?? 0) + log(upSpeed / downSpeed)
        if move.direction == .down, let palmRise = move.lowestPalmRise, palmRise <= config.hangingPalmRise {
            lean += move.isSwipe ? config.hangingDropLean : config.hangingHandLean
        }
        return min(max(lean, -config.maxReadingLean), config.maxReadingLean)
    }

    /// Fingers that swing back and forth without a rest move about equally fast both ways, so their speeds
    /// say nothing about the direction.
    private func isPartOfRapidSwiping(_ move: Move) -> Bool {
        quickMovesInARow >= config.minQuickMovesInARow && move.duration <= config.maxQuickMoveSeconds
    }

    /// Measured over two camera frames.
    private func recentSpeed(in direction: Direction) -> Double {
        guard recentPositions.count == 3 else { return 0 }
        let steps = zip(recentPositions, recentPositions.dropFirst()).map { start, end in
            (end.tipHeight - start.tipHeight) * direction.rawValue
        }
        let elapsedSeconds = recentPositions[2].time.timeIntervalSince(recentPositions[0].time)
        guard elapsedSeconds > 0, steps.allSatisfy({ $0 > 0 }) else { return 0 }
        return steps.reduce(0, +) / elapsedSeconds
    }

    private func isLedByFingertip(from start: FingerPosition, to end: FingerPosition) -> Bool {
        let tipTravel = end.tipHeight - start.tipHeight
        let knuckleTravel = (end.knuckleHeight - start.knuckleHeight) * (tipTravel > 0 ? 1 : -1)
        return knuckleTravel <= abs(tipTravel) * config.maxKnuckleTravelFraction
    }
}
