import CoreGraphics
import Foundation
import Synchronization

/// Moves the cursor in Quartz points: x to the right, y down, origin at the top left of the main display.
/// Every host time is in seconds of the host clock.
protocol CursorMoving: Sendable {
    /// Starts from where the cursor is, on the display it is on. False while the real pointer is in use.
    func begin() -> Bool
    /// `hostTime` is when the camera took the picture. False if the real pointer was used since `begin`: nothing moves
    /// then, and following has to begin again.
    func follow(_ movement: SIMD2<Double>, hostTime: TimeInterval) -> Bool
    /// Ends following and goes back in one step to where the cursor was for that picture. Does nothing if the real
    /// pointer was used since `begin`.
    func goBack(toHostTime: TimeInterval)
    /// Ends following. Nothing moves after this until the next `begin`.
    func stop()
    /// macOS lately dropped the movements, although the real pointer was not used (S4).
    var isBlocked: Bool { get }
}

/// Keeps the cursor in place for a click. Pointing goes on meanwhile.
protocol CursorHolding: Sendable {
    /// Where the finger had put the cursor in this picture. `nil` if following had not begun by then or has ended, if
    /// the real pointer was used since, or if macOS drops the movements.
    func clickPlace(atHostTime: TimeInterval) -> CGPoint?
    /// Goes to that place in one step and stays there until `letGo`. False if there is none.
    func hold(atHostTime: TimeInterval) -> Bool
    /// False once following has ended or the real pointer was used.
    var isStillHeld: Bool { get }
    func letGo()
}

/// Moves the cursor on every screen refresh. Before every single event it asks whether the real pointer is free (T1).
final class CursorAnimator: CursorMoving, CursorHolding {
    private struct State {
        var motion: CursorMotion
        var blockedCheck: BlockedMovementCheck
        /// How often the real pointer had been used when following began.
        var useCountAtBegin = 0
        /// The same when the app last moved the cursor. After another use, that place no longer holds.
        var useCountAtLatestMove: Int?
    }

    private let state: Mutex<State>
    private let injector: any CursorInjecting
    private let realPointer: any RealPointerMonitoring
    private let now: @Sendable () -> TimeInterval
    private let followsScreenRefreshes: Bool
    @MainActor private lazy var refreshes = ScreenRefreshes { [weak self] elapsedSeconds in
        self?.advance(bySeconds: elapsedSeconds) ?? false
    }

    /// Tests keep their own time, and call `advance(bySeconds:)` instead of the screen.
    init(
        config: PointingConfig,
        injector: any CursorInjecting,
        realPointer: any RealPointerMonitoring,
        now: @escaping @Sendable () -> TimeInterval = { HostClock.now },
        followsScreenRefreshes: Bool = true
    ) {
        state = Mutex(State(motion: CursorMotion(config: config), blockedCheck: BlockedMovementCheck(config: config)))
        self.injector = injector
        self.realPointer = realPointer
        self.now = now
        self.followsScreenRefreshes = followsScreenRefreshes
    }

    func begin() -> Bool {
        let time = now()
        guard case .free(let useCount) = realPointer.state(atHostTime: time) else { return false }
        return state.withLock { state in
            let isOwnPlaceValid = state.useCountAtLatestMove == useCount && !state.blockedCheck.isBlocked
            let ownPlace = isOwnPlaceValid ? state.motion.ownPlace(at: time) : nil
            // The display of the app's own last place may be gone.
            for position in [ownPlace, injector.reportedPosition].compactMap(\.self) {
                guard let displayBounds = injector.displayBounds(at: position) else { continue }
                state.motion.begin(at: position, within: displayBounds)
                state.blockedCheck.begin(at: position, time: time)
                state.useCountAtBegin = useCount
                return true
            }
            return false
        }
    }

    func follow(_ movement: SIMD2<Double>, hostTime: TimeInterval) -> Bool {
        let isFollowing = state.withLock { state in
            stopIfRealPointerWasUsed(&state)
            guard state.motion.isFollowing else { return false }
            state.motion.follow(movement, pictureTime: hostTime)
            return true
        }
        if isFollowing, followsScreenRefreshes {
            Task { @MainActor in refreshes.start() }
        }
        return isFollowing
    }

    func goBack(toHostTime: TimeInterval) {
        state.withLock { state in
            stopIfRealPointerWasUsed(&state)
            send(state.motion.goBack(toPictureTime: toHostTime), in: &state)
        }
    }

    func stop() {
        state.withLock { $0.motion.stop() }
    }

    var isBlocked: Bool { state.withLock { $0.blockedCheck.isBlocked } }

    func clickPlace(atHostTime time: TimeInterval) -> CGPoint? {
        state.withLock { clickPlace(atHostTime: time, in: &$0) }
    }

    func hold(atHostTime time: TimeInterval) -> Bool {
        state.withLock { state in
            guard clickPlace(atHostTime: time, in: &state) != nil else { return false }
            send(state.motion.hold(atPictureTime: time), in: &state)
            return true
        }
    }

    var isStillHeld: Bool {
        state.withLock { state in
            stopIfRealPointerWasUsed(&state)
            return state.motion.isHeld && state.motion.isFollowing
        }
    }

    func letGo() {
        state.withLock { $0.motion.letGo() }
    }

    /// Returns whether the cursor still follows.
    func advance(bySeconds elapsedSeconds: TimeInterval) -> Bool {
        // Sending under the lock means nothing can move once `stop()` has returned.
        state.withLock { state in
            stopIfRealPointerWasUsed(&state)
            send(state.motion.advance(bySeconds: elapsedSeconds), in: &state)
            return state.motion.isFollowing
        }
    }

    private func clickPlace(atHostTime time: TimeInterval, in state: inout State) -> CGPoint? {
        stopIfRealPointerWasUsed(&state)
        guard !state.blockedCheck.isBlocked else { return nil }
        return state.motion.place(atPictureTime: time)
    }

    private func stopIfRealPointerWasUsed(_ state: inout State) {
        guard realPointer.state(atHostTime: now()) != .free(useCount: state.useCountAtBegin) else { return }
        state.motion.stop()
    }

    private func send(_ step: CursorMotion.Step?, in state: inout State) {
        guard let step else { return }
        injector.moveCursor(to: step.position, delta: step.delta)
        let time = now()
        state.motion.hasSent(step.position, at: time)
        state.useCountAtLatestMove = state.useCountAtBegin
        state.blockedCheck.expectCursor(at: step.position, since: time)
        if state.blockedCheck.isDue(at: time), let reportedPosition = injector.reportedPosition {
            state.blockedCheck.check(reportedPosition: reportedPosition, at: time)
        }
    }
}
