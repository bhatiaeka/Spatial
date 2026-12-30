import Foundation
import simd

/// Turns two-finger swipes to the left and right into scroll distance.
///
/// Every quick move of the fingertips to the side is a swipe, unless it goes against the direction in which the user
/// seems to be swiping. Then it only gets the hand ready or brings it back.
struct SidewaysSwipeTracker: Sendable {
    /// Where the hand was in one camera frame. Positions are in hand lengths, in the mirrored camera frame with its
    /// origin at the bottom left.
    private struct Sample {
        let time: Date
        /// Counts only the time the hand was in sight, so that a stroke is not cut short where the camera lost it.
        let secondsInSight: TimeInterval
        /// The same, but with more of the time out of sight. A slow move that the camera lost must not look fast.
        /// Tells how fast a move set off and whether it is fast enough for a swipe.
        let secondsForSetOff: TimeInterval
        var indexTip: SIMD2<Double>
        var middleTip: SIMD2<Double>?

        mutating func scale(by factor: Double) {
            indexTip *= factor
            middleTip = middleTip.map { $0 * factor }
        }
    }

    /// A fingertip move in one direction, from one turn to the next.
    private struct Move {
        let direction: SidewaysDirection
        var start: Sample
        var furthest: Sample
        var topSpeed = 0.0
        /// The same on the clock of `secondsForSetOff`, so that a swipe is not too slow only because the camera lost it.
        var topSpeedForSwipe = 0.0
        /// When the fingertip set off, on the clock of `secondsForSetOff`.
        var setOffAt: TimeInterval?
        /// The speed of the first part of the move, once the fingertip has covered it.
        var setOffSpeed: Double?
        var isSwipe = false

        var travel: Double { (furthest.indexTip.x - start.indexTip.x) * direction.rawValue }

        init(_ direction: SidewaysDirection, from start: Sample) {
            self.direction = direction
            self.start = start
            furthest = start
        }

        /// When the fingertip passes this distance from the start on its way to the sample.
        func time(passing distance: Double, onWayTo sample: Sample) -> TimeInterval? {
            let newTravel = (sample.indexTip.x - start.indexTip.x) * direction.rawValue
            guard travel < distance, distance <= newTravel else { return nil }
            let fraction = (distance - travel) / (newTravel - travel)
            return simd_mix(furthest.secondsForSetOff, sample.secondsForSetOff, fraction)
        }

        mutating func scale(by factor: Double) {
            start.scale(by: factor)
            furthest.scale(by: factor)
            topSpeed *= factor
            topSpeedForSwipe *= factor
            setOffSpeed = setOffSpeed.map { $0 * factor }
        }
    }

    private let config: SidewaysSwipeConfig
    private let turningDistance: Double
    private let maxCatchUpTravel: Double
    private var handScale = 1.0
    private var recentSamples: [Sample] = []
    private var move: Move?
    private var directionEstimate: SidewaysDirectionEstimate
    private var latestSwipe: (direction: SidewaysDirection, movedAt: Date)?

    /// The part of the movement that has to look like a swipe.
    private var strokeSamples: ArraySlice<Sample> {
        guard let latest = recentSamples.last else { return [] }
        return recentSamples.drop { latest.secondsInSight - $0.secondsInSight > config.strokeSeconds }
    }

    init(config: ScrollConfig) {
        self.config = config.sideways
        directionEstimate = SidewaysDirectionEstimate(config: config.sideways)
        turningDistance = config.swipeTurningDistance
        maxCatchUpTravel = config.maxCatchUpTravel
    }

    /// The distance is positive for a swipe to the right.
    mutating func swipeProgress(movingTo hand: HandFrame, handScale: Double) -> SwipeProgress {
        guard let indexTip = hand.frameLandmarks[.indexTip] else { return SwipeProgress() }
        rescale(to: handScale)
        let latestSample = recentSamples.last
        let secondsHidden = latestSample.map { hand.capturedAt.timeIntervalSince($0.time) } ?? .infinity
        var sample = Sample(
            time: hand.capturedAt,
            secondsInSight: (latestSample?.secondsInSight ?? 0) + min(secondsHidden, config.longestStepSeconds),
            secondsForSetOff: (latestSample?.secondsForSetOff ?? 0)
                + min(secondsHidden, config.longestStepSecondsForSetOff),
            indexTip: indexTip,
            middleTip: hand.frameLandmarks[.middleTip]
        )
        sample.scale(by: 1 / handScale)
        recentSamples = recentSamples.filter {
            sample.time.timeIntervalSince($0.time) <= config.strokeSeconds + config.maxSecondsHidden
        } + [sample]

        // After a longer time out of sight the hand may have done anything, and a swipe must not make the page jump.
        let maxSecondsHidden = move?.isSwipe == true ? config.strokeSeconds : config.maxSecondsHidden
        var move = self.move ?? Move(.left, from: sample)
        if secondsHidden > maxSecondsHidden || Self.extent(of: strokeSamples).x < turningDistance {
            move = Move(move.direction, from: sample)
        } else if hasTurned(sample, from: move) {
            move = Move(move.direction.opposite, from: move.furthest)
        }
        let progress = extend(&move, to: sample)
        if move.setOffSpeed != nil {
            directionEstimate.noteMovement(at: move.furthest.time)
        }
        self.move = move
        return progress
    }

    /// Whether the latest swipe is recent enough for another one to follow.
    func isSwiping(at time: Date) -> Bool {
        guard let latestSwipe else { return false }
        return time.timeIntervalSince(latestSwipe.movedAt) <= config.maxSecondsBetweenSwipes
    }

    /// Whether an up or down movement still belongs to the latest swipe to the side. The fingers also rise or sink on
    /// their way out and back.
    func isUpOrDownPartOfSwipe(at time: Date) -> Bool {
        guard let latestSwipe,
              time.timeIntervalSince(latestSwipe.movedAt) <= config.returnSeconds else { return false }
        // Where the finger turns, the way out and the way back cancel each other, so every step counts by itself.
        let tips = strokeSamples.map(\.indexTip)
        let pathLength = zip(tips, tips.dropFirst()).reduce(SIMD2<Double>.zero) { $0 + simd_abs($1.1 - $1.0) }
        // A finger at rest still trembles a little in every direction.
        return pathLength.x > pathLength.y || pathLength.y < turningDistance
    }

    /// The hand can turn out to be larger than it looked, which must not count as movement.
    private mutating func rescale(to newHandScale: Double) {
        guard newHandScale != handScale else { return }
        let factor = handScale / newHandScale
        for index in recentSamples.indices { recentSamples[index].scale(by: factor) }
        move?.scale(by: factor)
        directionEstimate.scale(by: factor)
        handScale = newHandScale
    }

    private mutating func extend(_ move: inout Move, to sample: Sample) -> SwipeProgress {
        let step = (sample.indexTip.x - move.furthest.indexTip.x) * move.direction.rawValue
        var speed = RecentSpeed.measure(
            recentSamples.suffix(RecentSpeed.sampleCount).map { ($0.time, $0.indexTip.x) },
            towards: move.direction.rawValue
        )
        move.topSpeed = max(move.topSpeed, speed)
        move.topSpeedForSwipe = max(move.topSpeedForSwipe, RecentSpeed.measure(
            recentSamples.suffix(RecentSpeed.sampleCount).map {
                (Date(timeIntervalSinceReferenceDate: $0.secondsForSetOff), $0.indexTip.x)
            },
            towards: move.direction.rawValue
        ))
        var newTravel = max(step, 0)
        if step > 0 {
            measureSetOff(of: &move, onWayTo: sample)
            move.furthest = sample
        }
        if !move.isSwipe {
            move.isSwipe = isSwipe(move)
            guard move.isSwipe else { return SwipeProgress() }
            newTravel = min(move.travel, maxCatchUpTravel)
            speed = move.topSpeed
        }
        if newTravel > 0 {
            latestSwipe = (move.direction, sample.time)
        }
        return SwipeProgress(distance: newTravel * move.direction.rawValue, speed: speed)
    }

    private func isSwipe(_ move: Move) -> Bool {
        // Before the turn the fingers moved the other way, which would cancel out part of the move.
        let samples = strokeSamples.drop { $0.time < move.start.time }
        guard move.topSpeedForSwipe >= config.minSpeed,
              let first = samples.first, let last = samples.last else { return false }
        let tipTravel = (last.indexTip.x - first.indexTip.x) * move.direction.rawValue
        return tipTravel >= config.minTravel
            && move.setOffSpeed != nil
            && !isMiddleFingerApart(in: samples, from: move.direction)
            && !isPartOfUpOrDownSwipe
            && directionEstimate.allowsSwipe(move.direction, isRightAfterOppositeSwipe: isRightAfterOppositeSwipe(move))
    }

    private mutating func measureSetOff(of move: inout Move, onWayTo sample: Sample) {
        // A hand that turns out to be larger can make the move cover the same distance again.
        guard move.setOffSpeed == nil else { return }
        move.setOffAt = move.setOffAt ?? move.time(passing: turningDistance, onWayTo: sample)
        guard let setOffAt = move.setOffAt,
              let coveredAt = move.time(passing: config.setOffTravel, onWayTo: sample) else { return }
        // Both can lie between the same two camera frames, but never at the same time.
        let speed = (config.setOffTravel - turningDistance) / (coveredAt - setOffAt)
        move.setOffSpeed = speed
        directionEstimate.learn(from: move.direction, setOffSpeed: speed, startedAt: move.start.time)
    }

    private func isRightAfterOppositeSwipe(_ move: Move) -> Bool {
        guard let latestSwipe, latestSwipe.direction != move.direction else { return false }
        return move.start.time.timeIntervalSince(latestSwipe.movedAt) <= config.directionMemorySeconds
    }

    /// Fingers that swipe up or down often swing to the side where they turn.
    private var isPartOfUpOrDownSwipe: Bool {
        guard let latest = recentSamples.last else { return false }
        let extent = Self.extent(of: recentSamples.drop {
            latest.time.timeIntervalSince($0.time) > config.upOrDownSeconds
        })
        return extent.x < extent.y * config.minSidewaysRatio
    }

    /// The width and height of the area that the index fingertip crossed.
    private static func extent(of samples: ArraySlice<Sample>) -> SIMD2<Double> {
        guard let first = samples.first?.indexTip else { return .zero }
        let tips = samples.map(\.indexTip)
        return tips.reduce(first, simd_max) - tips.reduce(first, simd_min)
    }

    /// Fingers that open or close one after the other are not swiping. Fast swipes often hide the middle fingertip,
    /// which then says nothing. Right before it is lost, it is often mistaken for the index fingertip, so it also says
    /// nothing if most of the move came after that.
    private func isMiddleFingerApart(in samples: ArraySlice<Sample>, from direction: SidewaysDirection) -> Bool {
        let positions = samples.compactMap(\.middleTip)
        guard positions.count > 1, let first = positions.first, let last = positions.last,
              let start = samples.first, let end = samples.last,
              let lastWithBoth = samples.last(where: { $0.middleTip != nil }) else { return false }
        let indexTravel = (end.indexTip.x - start.indexTip.x) * direction.rawValue
        let indexTravelWithBoth = (lastWithBoth.indexTip.x - start.indexTip.x) * direction.rawValue
        guard indexTravelWithBoth >= indexTravel * config.minTravelFractionWithBothFingertips else { return false }
        let travel = last - first
        return travel.x * direction.rawValue < abs(travel.y)
    }

    private func hasTurned(_ sample: Sample, from move: Move) -> Bool {
        (move.furthest.indexTip.x - sample.indexTip.x) * move.direction.rawValue >= turningDistance
    }
}
