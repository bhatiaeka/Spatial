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
    /// Sent whenever another app comes to the front or the user changes where scrolling is allowed.
    case scrollContextChanged(isScrollPaused: Bool)
    case handReading(HandReading)
}

/// The anti-Midas-touch state machine: decides when a visible hand may act.
actor GestureEngine {
    /// Only the newest state is buffered, because consumers act on the current one.
    nonisolated let states: AsyncStream<EngineState>
    private(set) var state: EngineState = .pausedByUser

    private let config: GestureConfig
    private let pageScroller: any PageScrolling
    private let statesContinuation: AsyncStream<EngineState>.Continuation
    private var handReadiness: HandReadiness
    private var scrollRecognizer: TwoFingerScrollRecognizer
    /// Kept apart from `state` because an interruption can begin or end while paused by the user.
    private var isCameraInterrupted = false
    /// Kept apart from `state` so pausing or an interruption cannot cut a typing suppression short.
    private var typingSuppressionEnd = Date.distantPast
    private var lastReadingTime: Date?
    private var isScrollPaused = false

    init(config: GestureConfig, pageScroller: any PageScrolling) {
        self.config = config
        self.pageScroller = pageScroller
        handReadiness = HandReadiness(config: config)
        scrollRecognizer = TwoFingerScrollRecognizer(config: config)
        (states, statesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func handle(_ event: EngineEvent) {
        switch event {
        case .trackingEnabled(let time):
            resume(at: time)
        case .trackingDisabled:
            pageScroller.stop()
            enter(.pausedByUser)
        case .interruptionBegan:
            pageScroller.stop()
            isCameraInterrupted = true
            guard state != .pausedByUser else { return }
            enter(.interrupted)
        case .interruptionEnded(let time):
            isCameraInterrupted = false
            guard state != .pausedByUser else { return }
            resume(at: time)
        case .keystroke(let time):
            pageScroller.stop()
            typingSuppressionEnd = time.addingTimeInterval(config.typingSuppressionSeconds)
            guard state.isCameraNeeded else { return }
            enter(.suppressedByTyping(until: typingSuppressionEnd))
        case .scrollContextChanged(let isScrollPaused):
            self.isScrollPaused = isScrollPaused
            endScroll()
        case .handReading(let reading):
            evaluate(reading)
        }
    }

    /// The hand stays armed, but the pose must be held again to scroll.
    private func endScroll() {
        pageScroller.stop()
        scrollRecognizer.reset()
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
        scrollRecognizer.reset()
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
            lossToleranceSeconds: scrollRecognizer.isScrolling
                ? config.scroll.handLossToleranceSeconds
                : config.handLossToleranceSeconds
        )
        let movement = scrollMovement(with: usableHand, at: reading.capturedAt)
        if visibleHandState != state {
            publish(visibleHandState)
        }
        // Sent from here rather than through a stream, so nothing can scroll after a later keystroke or pause.
        if movement.pixels != 0 {
            pageScroller.follow(movement)
        }
    }

    /// The state while nothing blocks the hand.
    private var visibleHandState: EngineState {
        guard handReadiness.isReady else { return .idle }
        return scrollRecognizer.isScrolling ? .activeContinuous(.verticalScroll) : .armed
    }

    private func scrollMovement(with usableHand: HandFrame?, at time: Date) -> PageMovement {
        guard !isScrollPaused else { return PageMovement() }
        guard handReadiness.isPresent else {
            scrollRecognizer.reset()
            return PageMovement()
        }
        return scrollRecognizer.update(with: usableHand, at: time, isArmed: handReadiness.isReady)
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
    private func usableHand(in reading: HandReading) -> HandFrame? {
        guard case .hand(let frame) = reading else { return nil }
        let isUsable = scrollRecognizer.isScrolling
            ? handReadiness.canKeepScrolling(with: frame)
            : handReadiness.canArm(with: frame)
        return isUsable ? frame : nil
    }
}
