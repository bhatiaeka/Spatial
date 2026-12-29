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
    /// Sent whenever another app comes to the front or the user changes where scrolling and zooming are allowed.
    case appContextChanged(arePageGesturesPaused: Bool)
    case handReading(HandReading)
}

/// The anti-Midas-touch state machine: decides when a visible hand may act.
actor GestureEngine {
    /// Only the newest state is buffered, because consumers act on the current one.
    nonisolated let states: AsyncStream<EngineState>
    private(set) var state: EngineState = .pausedByUser

    private let config: GestureConfig
    private let pageScroller: any PageScrolling
    private let pageZoomer: any PageZooming
    private let statesContinuation: AsyncStream<EngineState>.Continuation
    private var handReadiness: HandReadiness
    private var scrollRecognizer: TwoFingerScrollRecognizer
    private var zoomRecognizer: PinchZoomRecognizer
    /// Kept apart from `state` because an interruption can begin or end while paused by the user.
    private var isCameraInterrupted = false
    /// Kept apart from `state` so pausing or an interruption cannot cut a typing suppression short.
    private var typingSuppressionEnd = Date.distantPast
    private var lastReadingTime: Date?
    private var arePageGesturesPaused = false

    init(config: GestureConfig, pageScroller: any PageScrolling, pageZoomer: any PageZooming) {
        self.config = config
        self.pageScroller = pageScroller
        self.pageZoomer = pageZoomer
        handReadiness = HandReadiness(config: config)
        scrollRecognizer = TwoFingerScrollRecognizer(config: config)
        zoomRecognizer = PinchZoomRecognizer(config: config)
        (states, statesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func handle(_ event: EngineEvent) {
        switch event {
        case .trackingEnabled(let time):
            resume(at: time)
        case .trackingDisabled:
            stopPage()
            enter(.pausedByUser)
        case .interruptionBegan:
            stopPage()
            isCameraInterrupted = true
            guard state != .pausedByUser else { return }
            enter(.interrupted)
        case .interruptionEnded(let time):
            isCameraInterrupted = false
            guard state != .pausedByUser else { return }
            resume(at: time)
        case .keystroke(let time):
            stopPage()
            typingSuppressionEnd = time.addingTimeInterval(config.typingSuppressionSeconds)
            guard state.isCameraNeeded else { return }
            enter(.suppressedByTyping(until: typingSuppressionEnd))
        case .appContextChanged(let arePageGesturesPaused):
            self.arePageGesturesPaused = arePageGesturesPaused
            endPageGesture()
        case .handReading(let reading):
            evaluate(reading)
        }
    }

    /// The hand stays armed, but a pose must be held again to scroll or zoom.
    private func endPageGesture() {
        stopPage()
        resetRecognizers()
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
        forgetHand()
        publish(newState)
    }

    private func forgetHand() {
        handReadiness.reset()
        resetRecognizers()
    }

    private func resetRecognizers() {
        scrollRecognizer.reset()
        zoomRecognizer.reset()
    }

    private func stopPage() {
        pageScroller.stop()
        pageZoomer.stop()
    }

    private func publish(_ newState: EngineState) {
        state = newState
        statesContinuation.yield(newState)
    }

    private func evaluate(_ reading: HandReading) {
        guard state.isCameraNeeded else { return }
        defer { lastReadingTime = reading.capturedAt }
        if case .suppressedByTyping = state {
            guard !isTypingSuppressed(at: reading.capturedAt) else { return }
            enter(.idle)
        }
        if hasGap(before: reading) {
            forgetHand()
        }
        let usableHand = usableHand(in: reading)
        handReadiness.update(
            isHandUsable: usableHand != nil,
            at: reading.capturedAt,
            lossToleranceSeconds: handLossToleranceSeconds(at: reading.capturedAt)
        )
        movePage(with: usableHand, at: reading.capturedAt)
        if visibleHandState != state {
            publish(visibleHandState)
        }
    }

    private func handLossToleranceSeconds(at time: Date) -> TimeInterval {
        if scrollRecognizer.isSwipingSideways(at: time) { return config.scroll.sideways.handLossToleranceSeconds }
        if scrollRecognizer.isScrolling { return config.scroll.handLossToleranceSeconds }
        return zoomRecognizer.isZooming ? config.zoom.exitSeconds : config.handLossToleranceSeconds
    }

    /// Sends from here rather than through a stream, so nothing can move after a later keystroke or pause.
    private func movePage(with usableHand: HandFrame?, at time: Date) {
        guard !arePageGesturesPaused else { return }
        guard handReadiness.isPresent else {
            resetRecognizers()
            return
        }
        // Both poses can linger, so the gesture that starts last ends the other. The fingers never hold a zoom's
        // start between two swipes in recordings.
        let wasScrolling = scrollRecognizer.isScrolling
        let zoomingHand = zoomingHand(from: usableHand)
        let movement = scrollRecognizer.update(
            with: scrollingHand(from: usableHand),
            at: time,
            isArmed: handReadiness.isReady,
            isZooming: zoomRecognizer.isZooming
        )
        if movement.pixels != 0 {
            pageScroller.follow(movement)
        }
        if scrollRecognizer.isScrolling, !wasScrolling {
            zoomRecognizer.reset()
            pageZoomer.stop()
        }
        let zoomMovement = zoomRecognizer.update(with: zoomingHand, at: time, isArmed: handReadiness.isReady)
        if zoomMovement.logFactor != 0 {
            // A scroll that has ended can still glide. A hand that only closes after a swipe must not cut that short.
            pageScroller.stop()
            pageZoomer.follow(zoomMovement)
        }
        if zoomRecognizer.isZooming, scrollRecognizer.isScrolling {
            scrollRecognizer.reset()
            pageScroller.stop()
        }
    }

    /// The state while nothing blocks the hand.
    private var visibleHandState: EngineState {
        if !handReadiness.isReady { return .idle }
        if scrollRecognizer.isScrolling { return .activeContinuous(.scroll) }
        return zoomRecognizer.isZooming ? .activeContinuous(.zoom) : .armed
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

    /// A hand that sank while zooming is too low to scroll.
    private func scrollingHand(from usableHand: HandFrame?) -> HandFrame? {
        guard let usableHand, scrollRecognizer.isScrolling || handReadiness.canArm(with: usableHand) else { return nil }
        return usableHand
    }

    /// A hand that sank between two swipes to the side is too low to start a zoom.
    private func zoomingHand(from usableHand: HandFrame?) -> HandFrame? {
        guard let usableHand, scrollRecognizer.isScrolling else { return usableHand }
        return handReadiness.canKeepScrolling(with: usableHand, isSwipingSideways: false) ? usableHand : nil
    }

    /// The hand in the reading, if it may act in the current state.
    private func usableHand(in reading: HandReading) -> HandFrame? {
        guard case .hand(let frame) = reading else { return nil }
        let isUsable = if scrollRecognizer.isScrolling {
            handReadiness.canKeepScrolling(
                with: frame,
                isSwipingSideways: scrollRecognizer.isSwipingSideways(at: reading.capturedAt)
            )
        } else if zoomRecognizer.isZooming {
            handReadiness.canKeepZooming(with: frame)
        } else {
            handReadiness.canArm(with: frame)
        }
        return isUsable ? frame : nil
    }
}
