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
    case handReading(HandReading)
}

/// The anti-Midas-touch state machine: decides when a visible hand may act.
actor GestureEngine {
    private enum HandPresence {
        case absent
        case dwelling(since: Date)
        case ready(lastSeenAt: Date)
    }

    /// Only the newest state is buffered, because consumers act on the current one.
    nonisolated let states: AsyncStream<EngineState>
    private(set) var state: EngineState = .pausedByUser

    private let config: GestureConfig
    private let scrollInjector: any ScrollInjecting
    private let statesContinuation: AsyncStream<EngineState>.Continuation
    private var handPresence: HandPresence = .absent
    private var scrollRecognizer: TwoFingerScrollRecognizer
    /// Kept apart from `state` because an interruption can begin or end while paused by the user.
    private var isCameraInterrupted = false
    /// Kept apart from `state` so pausing or an interruption cannot cut a typing suppression short.
    private var typingSuppressionEnd = Date.distantPast
    private var lastReadingTime: Date?

    init(config: GestureConfig, scrollInjector: any ScrollInjecting) {
        self.config = config
        self.scrollInjector = scrollInjector
        scrollRecognizer = TwoFingerScrollRecognizer(config: config)
        (states, statesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func handle(_ event: EngineEvent) {
        switch event {
        case .trackingEnabled(let time):
            resume(at: time)
        case .trackingDisabled:
            enter(.pausedByUser)
        case .interruptionBegan:
            isCameraInterrupted = true
            guard state != .pausedByUser else { return }
            enter(.interrupted)
        case .interruptionEnded(let time):
            isCameraInterrupted = false
            guard state != .pausedByUser else { return }
            resume(at: time)
        case .keystroke(let time):
            typingSuppressionEnd = time.addingTimeInterval(config.typingSuppressionSeconds)
            guard state.isCameraNeeded else { return }
            enter(.suppressedByTyping(until: typingSuppressionEnd))
        case .handReading(let reading):
            evaluate(reading)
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

    /// Every state entered this way starts without a hand. Arming restores the hand it was given.
    private func enter(_ newState: EngineState) {
        handPresence = .absent
        scrollRecognizer.reset()
        publish(newState)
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
        let readyHand = readyHand(in: reading)
        updateHandPresence(isHandReady: readyHand != nil, at: reading.capturedAt)
        updateScrolling(with: readyHand, at: reading.capturedAt)
    }

    private func isTypingSuppressed(at time: Date) -> Bool {
        let remainingSeconds = typingSuppressionEnd.timeIntervalSince(time)
        // A frame captured just before the keystroke can be evaluated after it, leaving slightly more
        // than the full time. Much more than that means the system clock was set back.
        let longestPlausibleSeconds = config.typingSuppressionSeconds + config.maxReadingGapSeconds
        return remainingSeconds > 0 && remainingSeconds <= longestPlausibleSeconds
    }

    /// Whether the camera stalled or the system clock was set back since the last reading. Either way
    /// the hand was not watched continuously.
    private func hasGap(before reading: HandReading) -> Bool {
        guard let lastReadingTime else { return false }
        let elapsedSeconds = reading.capturedAt.timeIntervalSince(lastReadingTime)
        return elapsedSeconds < 0 || elapsedSeconds > config.maxReadingGapSeconds
    }

    private func forgetHand() {
        switch state {
        case .armed, .activeContinuous: enter(.idle)
        case .pausedByUser, .interrupted, .suppressedByTyping, .idle: handPresence = .absent
        }
    }

    private func updateHandPresence(isHandReady: Bool, at time: Date) {
        switch (handPresence, isHandReady) {
        case (.absent, true):
            handPresence = .dwelling(since: time)
        case (.dwelling(let start), true) where time.timeIntervalSince(start) >= config.activationDwellSeconds:
            enter(.armed)
            handPresence = .ready(lastSeenAt: time)
        case (.dwelling, false):
            handPresence = .absent
        case (.ready, true):
            handPresence = .ready(lastSeenAt: time)
        case (.ready(let lastSeenAt), false)
            where time.timeIntervalSince(lastSeenAt) > config.handLossToleranceSeconds:
            enter(.idle)
        case (.absent, false), (.dwelling, true), (.ready, false):
            break
        }
    }

    private func updateScrolling(with readyHand: HandFrame?, at time: Date) {
        guard case .ready = handPresence else { return }
        let pixels = scrollRecognizer.update(with: readyHand, at: time)
        let newState: EngineState = scrollRecognizer.isScrolling ? .activeContinuous(.verticalScroll) : .armed
        if newState != state {
            publish(newState)
        }
        // Sent from here rather than through a stream, so nothing can scroll after a later keystroke or pause.
        if pixels != 0 {
            scrollInjector.scrollVertically(byPixels: pixels)
        }
    }

    /// The hand in the reading, if it is close enough and inside the active zone.
    private func readyHand(in reading: HandReading) -> HandFrame? {
        guard case .hand(let frame) = reading,
              frame.wristToMiddleMCPDistance >= config.minActivationHandScale,
              let palm = frame.frameLandmarks[.middleMCP] else { return nil }
        // The active zone is a fraction of the frame, so undo the aspect correction on x.
        let palmInFrame = CGPoint(x: palm.x / frame.aspectRatio, y: palm.y)
        return config.activeZone.contains(palmInFrame) ? frame : nil
    }
}
