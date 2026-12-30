import Foundation

/// What scrolling and zooming have to know about pointing.
enum RecentPointing: Equatable, Sendable {
    /// `handSize` is in frame heights.
    case now(handSize: Double)
    case justEnded
    case none

    var isPointing: Bool {
        if case .now = self { true } else { false }
    }
}

/// Decides when the cursor follows the raised index finger, and when it stops or goes back.
struct PointingRecognizer: Sendable {
    private enum Phase {
        case waiting
        case following(PointingSession)
    }

    private(set) var latestEnd: (reason: PointingEnd, time: TimeInterval)?

    private let config: PointingConfig
    private let cursor: any CursorMoving
    private var phase: Phase = .waiting
    private var entry: PointingEntry
    private var fall: PalmFall
    /// Pointing ended by itself, and no other gesture has started since.
    private var mayPointAgain = false

    init(config: PointingConfig, cursor: any CursorMoving) {
        self.config = config
        self.cursor = cursor
        entry = PointingEntry(config: config)
        fall = PalmFall(config: config)
    }

    var isPointing: Bool {
        if case .following = phase { true } else { false }
    }

    func recentPointing(at time: TimeInterval) -> RecentPointing {
        if case .following(let session) = phase { return .now(handSize: session.handSize) }
        return hasEnded(within: config.againWithinSeconds, before: time) ? .justEnded : .none
    }

    /// Returns whether pointing starts with this picture.
    mutating func update(
        with picture: CameraPicture,
        isHandInActiveZone: Bool,
        isHandReady: Bool,
        isScrollingOrZooming: Bool
    ) -> Bool {
        let time = picture.hostTime
        fall.update(with: picture.unsmoothed, at: time)
        defer { entry.rememberPalm(in: picture) }
        if case .following(var session) = phase {
            if let ending = session.update(with: picture, fall: fall) {
                finish(session, ending, at: time)
                mayPointAgain = true
            } else {
                phase = .following(session)
            }
            return false
        }
        let situation = PointingEntry.HandSituation(
            isInActiveZone: isHandInActiveZone,
            isReady: isHandReady,
            isScrollingOrZooming: isScrollingOrZooming,
            isPointingAgain: mayPointAgain && hasEnded(within: config.againWithinSeconds, before: time)
        )
        guard let handSize = entry.handSizeToStart(with: picture, in: situation),
              let session = PointingSession(startingWith: picture, handSize: handSize, config: config, cursor: cursor)
        else { return false }
        phase = .following(session)
        return true
    }

    /// Another gesture has started, or nothing may act any more. The cursor stays where it is.
    mutating func end(_ reason: PointingEnd, at time: TimeInterval) {
        end(PointingSession.Ending(reason: reason), at: time)
    }

    mutating func endByKeystroke(at time: TimeInterval) {
        guard case .following(let session) = phase else { return end(.keystroke, at: time) }
        end(session.endingByKeystroke(fall: fall, at: time), at: time)
    }

    private mutating func end(_ ending: PointingSession.Ending, at time: TimeInterval) {
        entry.reset()
        mayPointAgain = false
        guard case .following(let session) = phase else { return }
        finish(session, ending, at: time)
    }

    private mutating func finish(_ session: PointingSession, _ ending: PointingSession.Ending, at time: TimeInterval) {
        session.finish(ending)
        phase = .waiting
        latestEnd = (ending.reason, time)
    }

    private func hasEnded(within seconds: TimeInterval, before time: TimeInterval) -> Bool {
        guard let latestEnd else { return false }
        return time - latestEnd.time <= seconds
    }
}
