import Foundation
import simd

/// Decides when pinch zooming starts and ends, and how far to zoom in between.
///
/// Zooming takes the thumb and index finger, with the other fingers curled. It starts with the fingertips held
/// together, to zoom in, or apart, to zoom out.
struct PinchZoomRecognizer: Sendable {
    private struct Pinch {
        let fingertipDistance: Double
        /// In frame heights, like the hand length.
        let palmHeight: Double
        let handLength: Double
        let indexFinger: FingerExtension
        /// A touch can look like this too, but only briefly.
        let isFist: Bool
        /// The middle finger opens along with the index finger, as on the way to the two-finger pose.
        let isMiddleFingerOpening: Bool
    }

    private struct Session {
        var strokes: PinchTracker
        var pullDetector: ZoomOutPullDetector
        var poseLastSeenAt: Date
        /// Set while the hand looks relaxed: it makes a fist, or the index finger is bent and the fingertips rest
        /// without touching.
        var relaxedRest: (since: Date, fingertipDistance: Double)?
        var openHandSince: Date?
    }

    private enum Phase {
        case waiting
        case entering(PinchTracker.Direction, since: Date, lastHeldAt: Date, startingDistance: Double)
        case zooming(Session)
    }

    var isZooming: Bool {
        if case .zooming = phase { true } else { false }
    }

    private let config: GestureConfig
    private var phase: Phase = .waiting
    /// Survives a reset, because the closing hand is easily lost for a moment.
    private var lastApartBeforeArmed = Date.distantPast

    init(config: GestureConfig) {
        self.config = config
    }

    mutating func reset() {
        phase = .waiting
    }

    /// Returns how the page should zoom. The pose may be held before the hand is armed, but zooming only starts
    /// once it is.
    mutating func update(with hand: HandFrame?, at time: Date, isArmed: Bool) -> ZoomMovement {
        let pinch = hand.flatMap { pinch(in: $0) }
        guard case .zooming(var session) = phase else {
            updateEntry(with: pinch, at: time, isArmed: isArmed)
            return ZoomMovement()
        }
        if let pinch {
            session.poseLastSeenAt = time
            updateRelaxedRest(of: &session, with: pinch, at: time)
        } else if hand == nil {
            // A hand out of view may not have rested.
            session.relaxedRest = nil
        }
        session.openHandSince = isOpen(hand) ? session.openHandSince ?? time : nil
        guard !hasEnded(session, at: time) else {
            phase = .waiting
            return ZoomMovement()
        }
        var progress = PinchProgress()
        if let pinch {
            let pull = session.pullDetector.pull(
                closingTo: pinch.fingertipDistance,
                palmHeight: pinch.palmHeight,
                handLength: pinch.handLength,
                at: time
            )
            var strokes = session.strokes
            let strokeProgress = strokes.progress(movingTo: pinch.fingertipDistance, endingPull: pull, at: time)
            // A hand that relaxes or changes its pose after a touch opens too, and must not zoom in.
            let isOpeningIgnored = session.relaxedRest != nil || pinch.isMiddleFingerOpening
            if !isOpeningIgnored || strokeProgress.distance <= 0 {
                session.strokes = strokes
                progress = strokeProgress
            }
        }
        phase = .zooming(session)
        return zoomMovement(for: progress)
    }

    private func zoomMovement(for progress: PinchProgress) -> ZoomMovement {
        let zoom = config.zoom
        let glideSpeed = min(progress.speed * progress.speed / zoom.evenGlideStrokeSpeed, zoom.maxGlideSpeed)
        let seriesGain = min(
            1 + Double(progress.earlierStrokesInSeries) * zoom.glideGainPerStrokeInSeries,
            zoom.maxGlideSeriesGain
        )
        return ZoomMovement(
            logFactor: progress.distance * zoom.logFactorPerHandLength,
            glideLogFactorPerSecond: glideSpeed * seriesGain * zoom.logFactorPerHandLength
        )
    }

    private mutating func updateEntry(with pinch: Pinch?, at time: Date, isArmed: Bool) {
        guard let pinch, let direction = startingDirection(of: pinch) else {
            phase = .waiting
            return
        }
        if direction == .zoomOut, !isArmed {
            lastApartBeforeArmed = time
        }
        // Dropped camera frames could otherwise fill most of the hold without the pose being watched.
        guard case .entering(direction, let start, let lastHeldAt, var startingDistance) = phase,
              time.timeIntervalSince(lastHeldAt) <= config.handLossToleranceSeconds else {
            phase = .entering(direction, since: time, lastHeldAt: time, startingDistance: pinch.fingertipDistance)
            return
        }
        // A stroke can begin during the hold, and counts from where it began.
        startingDistance = switch direction {
        case .zoomIn: min(startingDistance, pinch.fingertipDistance)
        case .zoomOut: max(startingDistance, pinch.fingertipDistance)
        }
        let hasTouched = direction == .zoomOut || startingDistance <= config.zoom.maxClosestTouchDistance
        let requiredSeconds = direction == .zoomIn && hasClosedEarly(before: start)
            ? config.zoom.entrySecondsAfterEarlyClose
            : config.zoom.entrySeconds
        guard isArmed, hasTouched, time.timeIntervalSince(start) >= requiredSeconds else {
            phase = .entering(direction, since: start, lastHeldAt: time, startingDistance: startingDistance)
            return
        }
        lastApartBeforeArmed = .distantPast
        phase = .zooming(Session(
            strokes: PinchTracker(
                config: config.zoom,
                direction: direction,
                startingDistance: startingDistance,
                at: time
            ),
            pullDetector: ZoomOutPullDetector(config: config.zoom),
            poseLastSeenAt: time
        ))
    }

    /// A quick user closes the fingers to zoom out while the hand is still coming up.
    private func hasClosedEarly(before touchStart: Date) -> Bool {
        // Negative after the system clock was set back.
        let secondsSinceApart = touchStart.timeIntervalSince(lastApartBeforeArmed)
        return secondsSinceApart >= 0 && secondsSinceApart <= config.zoom.earlyCloseSeconds
    }

    private func startingDirection(of pinch: Pinch) -> PinchTracker.Direction? {
        // A fist brings the fingertips together too.
        guard pinch.indexFinger != .curled else { return nil }
        if pinch.fingertipDistance <= config.zoom.maxTouchingDistance { return .zoomIn }
        if pinch.fingertipDistance >= config.zoom.minApartDistance { return .zoomOut }
        return nil
    }

    /// Fingers about to touch look like a relaxed hand, but they keep moving.
    private func updateRelaxedRest(of session: inout Session, with pinch: Pinch, at time: Date) {
        let isBentAwayFromThumb = pinch.indexFinger != .extended
            && pinch.fingertipDistance > config.zoom.maxTouchingDistance
        guard isBentAwayFromThumb || pinch.isFist else {
            session.relaxedRest = nil
            return
        }
        if let rest = session.relaxedRest,
           abs(pinch.fingertipDistance - rest.fingertipDistance) < config.zoom.turningDistance { return }
        session.relaxedRest = (time, pinch.fingertipDistance)
    }

    /// An open hand cannot be mistaken for a pinch, so it ends the zoom sooner than any other pose.
    private func hasEnded(_ session: Session, at time: Date) -> Bool {
        if let openHandSince = session.openHandSince,
           time.timeIntervalSince(openHandSince) >= config.zoom.openHandSeconds { return true }
        if let relaxedRest = session.relaxedRest,
           time.timeIntervalSince(relaxedRest.since) >= config.zoom.relaxedRestSeconds { return true }
        return time.timeIntervalSince(session.poseLastSeenAt) >= config.zoom.exitSeconds
    }

    private func isOpen(_ hand: HandFrame?) -> Bool {
        guard let landmarks = hand?.handSpace?.landmarks else { return false }
        return [Finger.middle, .ring, .little].allSatisfy {
            landmarks.fingerExtension(of: $0, thresholds: config.fingerExtension) == .extended
        }
    }

    /// `nil` without the zoom pose. The index finger bends to reach the thumb and is straight further away. Once
    /// they touch, the thumb often hides its tip, which then seems curled.
    private func pinch(in hand: HandFrame) -> Pinch? {
        guard let handSpace = hand.handSpace, let palm = hand.frameLandmarks[.middleMCP] else { return nil }
        let landmarks = handSpace.landmarks
        guard let thumbTip = landmarks[.thumbTip], let indexTip = landmarks[.indexTip] else { return nil }
        let areOtherFingersCurled = [Finger.middle, .ring, .little].allSatisfy {
            landmarks.fingerExtension(of: $0, thresholds: config.fingerExtension) == .curled
        }
        let fingertipDistance = simd_distance(thumbTip, indexTip)
        let indexFinger = landmarks.fingerExtension(of: .index, thresholds: config.zoom.indexExtension)
        let isNearThumb = fingertipDistance <= config.zoom.maxBentIndexDistance
        guard areOtherFingersCurled, indexFinger == .extended || isNearThumb else { return nil }
        return Pinch(
            fingertipDistance: fingertipDistance,
            palmHeight: palm.y,
            handLength: handSpace.wristToMiddleMCPDistance,
            indexFinger: indexFinger,
            isFist: isCurled(.index, below: config.zoom.maxFistIndexRatio, in: landmarks),
            isMiddleFingerOpening: isNearThumb
                && !isCurled(.middle, below: config.zoom.maxCurledMiddleRatio, in: landmarks)
        )
    }

    private func isCurled(_ finger: Finger, below ratio: Double, in landmarks: HandLandmarks) -> Bool {
        let thresholds = FingerExtensionThresholds(extendedAboveRatio: ratio, curledBelowRatio: ratio)
        return landmarks.fingerExtension(of: finger, thresholds: thresholds) == .curled
    }
}
