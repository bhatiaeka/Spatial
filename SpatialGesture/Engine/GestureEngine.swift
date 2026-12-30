import CoreGraphics
import Foundation

enum EngineEvent: Sendable {
    case trackingEnabled(at: Date)
    case trackingDisabled
    /// Sent once when the first cause appears, however many overlap.
    case interruptionBegan
    /// Sent once when every cause has cleared.
    case interruptionEnded(at: Date)
    case keystroke(at: Date)
    /// Sent whenever another app comes to the front or the user changes where gestures are allowed.
    case appContextChanged(areGesturesPaused: Bool)
    case picture(CameraPicture)
}

/// The anti-Midas-touch state machine: decides when a visible hand may act.
actor GestureEngine {
    /// Only the newest state is buffered, because consumers act on the current one.
    nonisolated let states: AsyncStream<EngineState>
    private(set) var state: EngineState = .pausedByUser

    private let config: GestureConfig
    private let statesContinuation: AsyncStream<EngineState>.Continuation
    private var handReadiness: HandReadiness
    private var pageGestures: PageGestures
    /// Read by the tests only.
    private(set) var pointing: PointingRecognizer
    /// Kept apart from `state` because an interruption can begin or end while paused by the user.
    private var isCameraInterrupted = false
    /// Kept apart from `state` so pausing or an interruption cannot cut a typing suppression short.
    private var typingSuppressionEnd = Date.distantPast
    private var lastReadingTime: Date?
    private var latestHostTime: TimeInterval = 0
    private var areGesturesPaused = false

    init(
        config: GestureConfig,
        pageScroller: any PageScrolling,
        pageZoomer: any PageZooming,
        cursor: any CursorMoving
    ) {
        self.config = config
        handReadiness = HandReadiness(config: config)
        pageGestures = PageGestures(config: config, pageScroller: pageScroller, pageZoomer: pageZoomer)
        pointing = PointingRecognizer(config: config.pointing, cursor: cursor)
        (states, statesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func handle(_ event: EngineEvent) {
        switch event {
        case .trackingEnabled(let time):
            resume(at: time)
        case .trackingDisabled:
            pageGestures.stopPage()
            enter(.pausedByUser)
        case .interruptionBegan:
            pageGestures.stopPage()
            isCameraInterrupted = true
            guard state != .pausedByUser else { return }
            enter(.interrupted)
        case .interruptionEnded(let time):
            isCameraInterrupted = false
            guard state != .pausedByUser else { return }
            resume(at: time)
        case .keystroke(let time):
            pageGestures.stopPage()
            pointing.endByKeystroke(at: latestHostTime)
            typingSuppressionEnd = time.addingTimeInterval(config.typingSuppressionSeconds)
            guard state.isCameraNeeded else { return }
            enter(.suppressedByTyping(until: typingSuppressionEnd))
        case .appContextChanged(let areGesturesPaused):
            self.areGesturesPaused = areGesturesPaused
            endGesture()
        case .picture(let picture):
            evaluate(picture)
        }
    }

    /// Returns the gesture that is active after the picture. In one call, so that no other event comes in between.
    func handle(_ picture: CameraPicture) -> ContinuousGesture? {
        handle(.picture(picture))
        guard case .activeContinuous(let gesture) = state else { return nil }
        return gesture
    }

    /// The hand stays armed, but a pose must be held again.
    private func endGesture() {
        pageGestures.stopPage()
        pointing.end(.stopped, at: latestHostTime)
        pageGestures.reset()
        if case .activeContinuous = state {
            publish(visibleHandState)
        }
    }

    private func resume(at time: Date) {
        if isCameraInterrupted {
            enter(.interrupted)
        } else if isTypingSuppressed(at: time) {
            enter(.suppressedByTyping(until: typingSuppressionEnd))
        } else {
            enter(.idle)
        }
    }

    /// Every state entered this way starts without a hand.
    private func enter(_ newState: EngineState) {
        pointing.end(.stopped, at: latestHostTime)
        forgetHand()
        publish(newState)
    }

    private func forgetHand() {
        handReadiness.reset()
        pageGestures.reset()
    }

    private func publish(_ newState: EngineState) {
        state = newState
        statesContinuation.yield(newState)
    }

    private func evaluate(_ picture: CameraPicture) {
        guard state.isCameraNeeded else { return }
        let reading = picture.reading
        latestHostTime = picture.hostTime
        defer { lastReadingTime = reading.capturedAt }
        if case .suppressedByTyping = state {
            guard !isTypingSuppressed(at: reading.capturedAt) else { return }
            enter(.idle)
        }
        if hasGap(before: reading) {
            forgetHand()
        }
        let usableHand = usableHand(in: picture)
        handReadiness.update(
            isHandUsable: usableHand != nil,
            at: reading.capturedAt,
            lossToleranceSeconds: pointing.isPointing
                ? config.pointing.lossThatEndsSeconds
                : pageGestures.handLossToleranceSeconds(at: reading.capturedAt)
        )
        if !areGesturesPaused {
            movePageOrCursor(with: picture, usableHand)
        }
        if visibleHandState != state {
            publish(visibleHandState)
        }
    }

    /// Scrolling and zooming see every picture first, and the gesture that starts last ends the other (G1, G2). Sends
    /// from here rather than through a stream, so nothing can move after a later keystroke or pause.
    private func movePageOrCursor(with picture: CameraPicture, _ usableHand: HandFrame?) {
        let previousPageGesture = pageGestures.active
        pageGestures.movePage(
            with: usableHand,
            at: picture.reading.capturedAt,
            readiness: handReadiness,
            recentPointing: pointing.recentPointing(at: picture.hostTime)
        )
        if let pageGesture = pageGestures.active, pageGesture != previousPageGesture {
            pointing.end(pageGesture == .scroll ? .scroll : .zoom, at: picture.hostTime)
            return
        }
        let hasStarted = pointing.update(
            with: picture,
            isHandInActiveZone: picture.smoothedHand.map(handReadiness.canArm) ?? false,
            isHandReady: handReadiness.isReady,
            isScrollingOrZooming: pageGestures.active != nil
        )
        if hasStarted {
            pageGestures.reset()
            pageGestures.stopPage()
        }
    }

    /// The state while nothing blocks the hand.
    private var visibleHandState: EngineState {
        if pointing.isPointing { return .activeContinuous(.point) }
        guard handReadiness.isReady else { return .idle }
        return pageGestures.active.map(EngineState.activeContinuous) ?? .armed
    }

    private func isTypingSuppressed(at time: Date) -> Bool {
        let remainingSeconds = typingSuppressionEnd.timeIntervalSince(time)
        // A frame captured just before the keystroke can be evaluated after it, leaving slightly more
        // than the full time. Much more than that means the system clock was set back.
        let longestPlausibleSeconds = config.typingSuppressionSeconds + config.maxReadingDelaySeconds
        return remainingSeconds > 0 && remainingSeconds <= longestPlausibleSeconds
    }

    /// Whether the camera stalled or the system clock was set back since the last reading. Either way
    /// the hand was not watched continuously.
    private func hasGap(before reading: HandReading) -> Bool {
        guard let lastReadingTime else { return false }
        let elapsedSeconds = reading.capturedAt.timeIntervalSince(lastReadingTime)
        return elapsedSeconds < 0 || elapsedSeconds > config.maxReadingGapSeconds
    }

    /// The hand in the reading, if it may act in the current state.
    private func usableHand(in picture: CameraPicture) -> HandFrame? {
        guard let hand = picture.smoothedHand else { return nil }
        let isUsable = pointing.isPointing
            ? handReadiness.canKeepPointing(with: hand)
            : pageGestures.canUse(hand, readiness: handReadiness)
        return isUsable ? hand : nil
    }
}
