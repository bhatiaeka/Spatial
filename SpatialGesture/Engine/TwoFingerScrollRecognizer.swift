import Foundation

/// Decides when two-finger scrolling starts and ends, and how far to scroll in between.
///
/// Scrolling starts with the index and middle fingers extended and the ring and little fingers curled.
/// Tipping the fingers forward for a swipe hides that pose from the camera, so it only has to be seen
/// again from time to time.
struct TwoFingerScrollRecognizer: Sendable {
    private struct Session {
        /// The largest wrist-to-middle-knuckle distance seen with the pose. A hand tipped forward looks smaller.
        /// When it grows, all heights in hand lengths shrink a little. That looks like the whole hand moving,
        /// so it never scrolls.
        var handScale: Double
        var poseLastSeenAt: Date
        var otherPoseSince: Date?
        var verticalSwipes: FingerSwipeTracker
        var sidewaysSwipes: SidewaysSwipeTracker
        /// Along which the page last moved.
        var latestAxis: ScrollAxis?
    }

    private enum Phase {
        case waiting
        case entering(since: Date, lastHeldAt: Date)
        case scrolling(Session)
    }

    var isScrolling: Bool {
        if case .scrolling = phase { true } else { false }
    }

    /// Whether the latest swipe to the side is recent enough for another one to follow.
    func isSwipingSideways(at time: Date) -> Bool {
        guard case .scrolling(let session) = phase else { return false }
        return session.sidewaysSwipes.isSwiping(at: time)
    }

    /// The hand is then in use already, as while zooming, so a scroll starts as soon.
    var isPointing = false

    private let config: GestureConfig
    private var phase: Phase = .waiting

    init(config: GestureConfig) {
        self.config = config
    }

    mutating func reset() {
        phase = .waiting
    }

    /// Returns how the page should move. The pose may be held before the hand is armed, but scrolling only
    /// starts once it is.
    mutating func update(with hand: HandFrame?, at time: Date, isArmed: Bool, isZooming: Bool) -> PageMovement {
        guard case .scrolling(var session) = phase else {
            let isInUse = isZooming || isPointing
            let entrySeconds = isInUse ? config.scroll.entrySecondsWhileInUse : config.scroll.entrySeconds
            updateEntry(with: hand, at: time, isArmed: isArmed, entrySeconds: entrySeconds)
            return PageMovement()
        }
        updatePose(of: &session, with: hand, at: time)
        guard !hasEnded(session, at: time) else {
            phase = .waiting
            return PageMovement()
        }
        let movement = hand.map { movePage(in: &session, with: $0, at: time) }
        phase = .scrolling(session)
        return movement ?? PageMovement()
    }

    /// Each tracker sees every movement, because it has to follow the hand back too.
    private func movePage(in session: inout Session, with hand: HandFrame, at time: Date) -> PageMovement {
        let sidewaysProgress = session.sidewaysSwipes.swipeProgress(movingTo: hand, handScale: session.handScale)
        let verticalProgress = fingerPosition(in: hand, handScale: session.handScale)
            .map { session.verticalSwipes.swipeProgress(movingTo: $0) } ?? SwipeProgress()
        // The fingers also rise or sink slowly at the end of a stroke to the side. A swipe up or down can drift to the
        // side and is slow at its end too, so once it has moved the page it keeps it while it goes on.
        let isStillMovingSideways = sidewaysProgress.distance != 0
            && session.latestAxis != .vertical
            && verticalProgress.speed < config.scroll.sideways.minSpeed
        let isSideways = verticalProgress.distance == 0
            || isStillMovingSideways
            || session.sidewaysSwipes.isUpOrDownPartOfSwipe(at: time)
        let movement = isSideways
            ? pageMovement(.horizontal, for: sidewaysProgress)
            : pageMovement(.vertical, for: verticalProgress)
        if movement.pixels != 0 {
            session.latestAxis = movement.axis
        }
        return movement
    }

    private func pageMovement(_ axis: ScrollAxis, for progress: SwipeProgress) -> PageMovement {
        let fingerPixelsPerSecond = progress.speed * config.scroll.pixelsPerHandLength
        let glidePixelsPerSecond = fingerPixelsPerSecond * progress.speed / config.scroll.evenGlideSwipeSpeed
        let seriesGain = 1 + Double(progress.earlierSwipesInSeries) * config.scroll.glideGainPerSwipeInSeries
        // The content goes where the fingers go. Moving up reveals what is further down, but moving to the right
        // reveals what is further to the left.
        let revealingDirection: Double = axis == .vertical ? 1 : -1
        return PageMovement(
            axis: axis,
            pixels: progress.distance * revealingDirection * config.scroll.pixelsPerHandLength,
            glidePixelsPerSecond: min(glidePixelsPerSecond, config.scroll.maxGlidePixelsPerSecond)
                * min(seriesGain, config.scroll.maxGlideSeriesGain)
        )
    }

    private mutating func updateEntry(
        with hand: HandFrame?,
        at time: Date,
        isArmed: Bool,
        entrySeconds: TimeInterval
    ) {
        guard let hand, let handSpace = hand.handSpace, isScrollPose(hand) else {
            phase = .waiting
            return
        }
        // Dropped camera frames could otherwise fill most of the hold without the pose being watched.
        guard case .entering(let start, let lastHeldAt) = phase,
              time.timeIntervalSince(lastHeldAt) <= config.handLossToleranceSeconds else {
            phase = .entering(since: time, lastHeldAt: time)
            return
        }
        guard isArmed, time.timeIntervalSince(start) >= entrySeconds else {
            phase = .entering(since: start, lastHeldAt: time)
            return
        }
        phase = .scrolling(Session(
            handScale: handSpace.wristToMiddleMCPDistance,
            poseLastSeenAt: time,
            verticalSwipes: FingerSwipeTracker(config: config.scroll),
            sidewaysSwipes: SidewaysSwipeTracker(config: config.scroll)
        ))
    }

    /// The full pose is clear even in a hanging hand, but only an upright hand can show another pose.
    private func updatePose(of session: inout Session, with hand: HandFrame?, at time: Date) {
        guard let hand, let handSpace = hand.handSpace else {
            session.otherPoseSince = nil
            return
        }
        if isScrollPose(hand) {
            session.otherPoseSince = nil
            session.poseLastSeenAt = time
            session.handScale = max(session.handScale, handSpace.wristToMiddleMCPDistance)
        } else if isUpright(handSpace, in: session), isOtherPose(handSpace.landmarks) {
            session.otherPoseSince = session.otherPoseSince ?? time
        } else {
            session.otherPoseSince = nil
        }
    }

    private func isUpright(_ handSpace: HandSpace, in session: Session) -> Bool {
        handSpace.wristToMiddleMCPDistance >= session.handScale * config.scroll.uprightHandScaleFraction
    }

    private func isOtherPose(_ landmarks: HandLandmarks) -> Bool {
        fingerExtension(of: .index, in: landmarks) == .curled
            || (fingerExtension(of: .ring, in: landmarks) == .extended
                && fingerExtension(of: .little, in: landmarks) == .extended)
    }

    private func hasEnded(_ session: Session, at time: Date) -> Bool {
        if let otherPoseSince = session.otherPoseSince,
           time.timeIntervalSince(otherPoseSince) >= config.scroll.exitSeconds { return true }
        return time.timeIntervalSince(session.poseLastSeenAt) > config.scroll.poseMemorySeconds
    }

    private func isScrollPose(_ hand: HandFrame) -> Bool {
        guard let landmarks = hand.handSpace?.landmarks,
              fingerExtension(of: .index, in: landmarks) == .extended,
              fingerExtension(of: .ring, in: landmarks) == .curled,
              fingerExtension(of: .little, in: landmarks) == .curled else { return false }
        return switch fingerExtension(of: .middle, in: landmarks) {
        case .extended: true
        // One raised finger at the top of the frame is pointing, unless the middle finger is clearly up too.
        case .unclear: !isPointing && isCutOffByFrameTop(hand)
        case .curled: false
        }
    }

    /// The middle fingertip is the first to leave the frame when the hand is held high.
    private func isCutOffByFrameTop(_ hand: HandFrame) -> Bool {
        guard let indexTip = hand.frameLandmarks[.indexTip] else { return false }
        return indexTip.y >= 1 - config.scroll.frameTopMargin
    }

    private func fingerExtension(of finger: Finger, in landmarks: HandLandmarks) -> FingerExtension {
        landmarks.fingerExtension(of: finger, thresholds: config.fingerExtension)
    }

    /// Dividing by the hand's size makes a swipe count the same near the camera and far from it.
    private func fingerPosition(in hand: HandFrame, handScale: Double) -> FingerPosition? {
        guard let tip = hand.frameLandmarks[.indexTip], let knuckle = hand.frameLandmarks.indexOrMiddleKnuckle else { return nil }
        let palmRise: Double? = if let middleKnuckle = hand.frameLandmarks[.middleMCP], let wrist = hand.frameLandmarks[.wrist] {
            (middleKnuckle.y - wrist.y) / handScale
        } else {
            nil
        }
        return FingerPosition(
            time: hand.capturedAt,
            tipHeight: tip.y / handScale,
            knuckleHeight: knuckle.y / handScale,
            palmRise: palmRise
        )
    }
}
