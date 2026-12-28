import Foundation
import simd

/// Decides when pinch zooming starts and ends, and how far to zoom in between.
///
/// Zooming takes the thumb and index finger, with the other fingers curled. Where the two fingertips start
/// decides the direction for as long as the pose lasts: touching zooms in, apart zooms out. Every zoom
/// comes with a move back to the start, which must not zoom.
struct PinchZoomRecognizer: Sendable {
    private enum Direction: Double {
        case zoomIn = 1
        case zoomOut = -1
    }

    /// Reach is the distance between the fingertips in hand lengths, negated while zooming out, so it always
    /// grows with the zoom.
    private enum Stroke {
        case zooming(furthestReach: Double)
        case returning(lowestReach: Double)
    }

    private struct Pinch {
        let fingertipDistance: Double
        let isIndexFingerStraight: Bool
    }

    private struct Session {
        let direction: Direction
        var stroke: Stroke
        var poseLastSeenAt: Date
        /// Set while the hand looks relaxed: the index finger is bent and the fingertips rest without touching.
        var relaxedRest: (since: Date, fingertipDistance: Double)?
    }

    private enum Phase {
        case waiting
        case entering(Direction, since: Date, lastHeldAt: Date, lowestReach: Double)
        case zooming(Session)
    }

    var isZooming: Bool {
        if case .zooming = phase { true } else { false }
    }

    private let config: GestureConfig
    private var phase: Phase = .waiting

    init(config: GestureConfig) {
        self.config = config
    }

    mutating func reset() {
        phase = .waiting
    }

    /// Returns the factor to zoom by, above 1 to enlarge. The pose may be held before the hand is armed, but
    /// zooming only starts once it is.
    mutating func update(with hand: HandFrame?, at time: Date, isArmed: Bool) -> Double {
        let pinch = hand?.handSpace.flatMap { pinch(in: $0.landmarks) }
        guard case .zooming(var session) = phase else {
            updateEntry(with: pinch, at: time, isArmed: isArmed)
            return 1
        }
        if let pinch {
            session.poseLastSeenAt = time
            updateRelaxedRest(of: &session, with: pinch, at: time)
        }
        guard !hasEnded(session, at: time) else {
            phase = .waiting
            return 1
        }
        var zoomedDistance = 0.0
        // A hand that only relaxes must not zoom. Fingers about to touch look the same, so for them the page catches
        // up at the touch.
        if let pinch, session.relaxedRest == nil {
            zoomedDistance = extend(&session.stroke, to: pinch.fingertipDistance * session.direction.rawValue)
        }
        phase = .zooming(session)
        return pow(config.zoom.factorPerHandLength, zoomedDistance * session.direction.rawValue)
    }

    private mutating func updateEntry(with pinch: Pinch?, at time: Date, isArmed: Bool) {
        guard let pinch, let direction = startingDirection(of: pinch) else {
            phase = .waiting
            return
        }
        let reach = pinch.fingertipDistance * direction.rawValue
        // Dropped camera frames could otherwise fill most of the hold without the pose being watched.
        guard case .entering(direction, let start, let lastHeldAt, var lowestReach) = phase,
              time.timeIntervalSince(lastHeldAt) <= config.handLossToleranceSeconds else {
            phase = .entering(direction, since: time, lastHeldAt: time, lowestReach: reach)
            return
        }
        lowestReach = min(lowestReach, reach)
        guard isArmed, time.timeIntervalSince(start) >= config.zoom.entrySeconds else {
            phase = .entering(direction, since: start, lastHeldAt: time, lowestReach: lowestReach)
            return
        }
        phase = .zooming(Session(
            direction: direction,
            stroke: .returning(lowestReach: lowestReach),
            poseLastSeenAt: time
        ))
    }

    private func startingDirection(of pinch: Pinch) -> Direction? {
        if pinch.fingertipDistance <= config.zoom.maxTouchingDistance { return .zoomIn }
        if pinch.fingertipDistance >= config.zoom.minApartDistance { return .zoomOut }
        return nil
    }

    /// Fingers about to touch look like a relaxed hand, but they keep moving.
    private func updateRelaxedRest(of session: inout Session, with pinch: Pinch, at time: Date) {
        guard !pinch.isIndexFingerStraight, pinch.fingertipDistance > config.zoom.maxTouchingDistance else {
            session.relaxedRest = nil
            return
        }
        if let rest = session.relaxedRest,
           abs(pinch.fingertipDistance - rest.fingertipDistance) < config.zoom.turningDistance { return }
        session.relaxedRest = (time, pinch.fingertipDistance)
    }

    private func hasEnded(_ session: Session, at time: Date) -> Bool {
        if let relaxedRest = session.relaxedRest,
           time.timeIntervalSince(relaxedRest.since) >= config.zoom.relaxedRestSeconds { return true }
        return time.timeIntervalSince(session.poseLastSeenAt) >= config.zoom.exitSeconds
    }

    /// Returns how far the fingers moved in the zoom's direction, in hand lengths. Only going further than
    /// before counts, so an unsteady hand held still does not creep.
    private func extend(_ stroke: inout Stroke, to reach: Double) -> Double {
        switch stroke {
        case .zooming(let furthestReach) where reach > furthestReach:
            stroke = .zooming(furthestReach: reach)
            return reach - furthestReach
        case .zooming(let furthestReach) where furthestReach - reach >= config.zoom.turningDistance:
            stroke = .returning(lowestReach: reach)
        case .returning(let lowestReach) where reach < lowestReach:
            stroke = .returning(lowestReach: reach)
        case .returning(let lowestReach) where reach - lowestReach >= config.zoom.turningDistance:
            stroke = .zooming(furthestReach: reach)
            return reach - lowestReach
        case .zooming, .returning:
            break
        }
        return 0
    }

    /// `nil` without the zoom pose. The index finger bends to reach the thumb and is straight further away.
    private func pinch(in landmarks: HandLandmarks) -> Pinch? {
        guard let thumbTip = landmarks[.thumbTip], let indexTip = landmarks[.indexTip] else { return nil }
        let areOtherFingersCurled = [Finger.middle, .ring, .little].allSatisfy {
            landmarks.fingerExtension(of: $0, thresholds: config.fingerExtension) == .curled
        }
        let fingertipDistance = simd_distance(thumbTip, indexTip)
        let indexFinger = landmarks.fingerExtension(of: .index, thresholds: config.zoom.indexExtension)
        let canIndexFingerBend = fingertipDistance <= config.zoom.maxBentIndexDistance
        guard areOtherFingersCurled, indexFinger == .extended || (indexFinger == .unclear && canIndexFingerBend) else {
            return nil
        }
        return Pinch(fingertipDistance: fingertipDistance, isIndexFingerStraight: indexFinger == .extended)
    }
}
