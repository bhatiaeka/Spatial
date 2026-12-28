import Foundation

/// Decides when the two-finger pose starts and ends a scroll: index and middle extended, ring and
/// little curled. The engine feeds it only while the hand is armed.
struct TwoFingerScrollRecognizer: Sendable {
    private enum Phase {
        case waiting
        case entering(since: Date, lastHeldAt: Date)
        /// `poseBrokenSince` is set from the first wrong pose or missing hand until the right pose returns.
        case scrolling(poseBrokenSince: Date?)
    }

    private enum PoseMatch {
        case held
        /// No finger is clearly wrong, but at least one is unclear.
        case unclear
        case broken
    }

    private static let requiredExtensions: [(finger: Finger, extension: FingerExtension)] = [
        (.index, .extended), (.middle, .extended), (.ring, .curled), (.little, .curled)
    ]

    var isScrolling: Bool {
        if case .scrolling = phase { true } else { false }
    }

    private let config: GestureConfig
    private var phase: Phase = .waiting

    init(config: GestureConfig) {
        self.config = config
    }

    mutating func reset() {
        phase = .waiting
    }

    /// A missing hand counts as a broken pose, so a scroll survives only if the hand comes back with
    /// the pose clearly held.
    mutating func update(with hand: HandFrame?, at time: Date) {
        let match = hand.map { poseMatch(in: $0.normalizedLandmarks) } ?? .broken
        switch (phase, match) {
        case (.waiting, .held):
            phase = .entering(since: time, lastHeldAt: time)
        case (.entering(let start, let lastHeldAt), .held):
            continueEntry(startedAt: start, lastHeldAt: lastHeldAt, at: time)
        case (.entering, .unclear), (.entering, .broken):
            phase = .waiting
        case (.scrolling(let breakTime?), _) where time.timeIntervalSince(breakTime) >= config.scrollExitSeconds:
            phase = .waiting
        case (.scrolling, .held):
            phase = .scrolling(poseBrokenSince: nil)
        case (.scrolling(poseBrokenSince: nil), .broken):
            phase = .scrolling(poseBrokenSince: time)
        case (.waiting, .unclear), (.waiting, .broken), (.scrolling, .unclear), (.scrolling, .broken):
            break
        }
    }

    private mutating func continueEntry(startedAt start: Date, lastHeldAt: Date, at time: Date) {
        // Dropped camera frames could otherwise fill most of the hold without the pose being watched.
        guard time.timeIntervalSince(lastHeldAt) <= config.handLossToleranceSeconds else {
            phase = .entering(since: time, lastHeldAt: time)
            return
        }
        let isHeldLongEnough = time.timeIntervalSince(start) >= config.scrollEntrySeconds
        phase = isHeldLongEnough ? .scrolling(poseBrokenSince: nil) : .entering(since: start, lastHeldAt: time)
    }

    private func poseMatch(in landmarks: HandLandmarks) -> PoseMatch {
        var match = PoseMatch.held
        for required in Self.requiredExtensions {
            let actual = landmarks.fingerExtension(of: required.finger, thresholds: config.fingerExtension)
            if actual == .unclear {
                match = .unclear
            } else if actual != required.extension {
                return .broken
            }
        }
        return match
    }
}
