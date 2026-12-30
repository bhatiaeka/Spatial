import CoreGraphics
import Foundation
import Synchronization

final class SimulatedClock: Sendable {
    private let current: Mutex<TimeInterval>

    init(_ time: TimeInterval) {
        current = Mutex(time)
    }

    var time: TimeInterval {
        get { current.withLock { $0 } }
        set { current.withLock { $0 = newValue } }
    }
}

/// A trackpad that nobody touches unless `add` says so.
final class SimulatedTrackpad: RealPointerMonitoring {
    private let use: Mutex<PointerUse>
    /// What `start` leads to.
    private let errorAfterStart: Mutex<PointerMonitorError?>
    private let recordedStarts = Mutex(0)

    /// Watches already, unless there is an error.
    init(error: PointerMonitorError? = nil) {
        use = Mutex(PointerUse(config: PointingConfig(), error: error))
        errorAfterStart = Mutex(error)
    }

    var startCount: Int { recordedStarts.withLock { $0 } }

    func start() {
        recordedStarts.withLock { $0 += 1 }
        let error = errorAfterStart.withLock { $0 }
        use.withLock { $0.error = error }
    }

    func stop() {
        use.withLock { $0.error = .notWatching }
    }

    func state(atHostTime time: TimeInterval) -> RealPointerState {
        use.withLock { $0.state(at: time) }
    }

    func add(_ input: PointerUse.Input, at time: TimeInterval) {
        use.withLock { $0.add(input, at: time) }
    }

    func setErrorAfterStart(_ error: PointerMonitorError?) {
        errorAfterStart.withLock { $0 = error }
    }
}

/// A cursor on displays that do not exist.
final class SimulatedCursor: CursorInjecting {
    static let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    static let screenCenter = CGPoint(x: 864, y: 558)

    private struct State {
        var position: CGPoint
        var displays: [CGRect]
        var sent: [(position: CGPoint, delta: SIMD2<Int>)] = []
        var isBlocked = false
    }

    private let state: Mutex<State>

    init(at position: CGPoint = SimulatedCursor.screenCenter, displays: [CGRect] = [SimulatedCursor.screen]) {
        state = Mutex(State(position: position, displays: displays))
    }

    var position: CGPoint { state.withLock { $0.position } }
    var reportedPosition: CGPoint? { position }
    var sent: [(position: CGPoint, delta: SIMD2<Int>)] { state.withLock { $0.sent } }

    func displayBounds(at position: CGPoint) -> CGRect? {
        state.withLock { $0.displays.first { $0.contains(position) } }
    }

    func moveCursor(to position: CGPoint, delta: SIMD2<Int>) {
        state.withLock {
            $0.sent.append((position, delta))
            if !$0.isBlocked { $0.position = position }
        }
    }

    /// By the real trackpad, or by macOS.
    func place(at position: CGPoint) {
        state.withLock { $0.position = position }
    }

    func unplugDisplay(at index: Int) {
        state.withLock { _ = $0.displays.remove(at: index) }
    }

    /// As if macOS dropped the app's events.
    func setBlocked(_ isBlocked: Bool) {
        state.withLock { $0.isBlocked = isBlocked }
    }
}

func distance(_ first: CGPoint, _ second: CGPoint) -> Double {
    hypot(first.x - second.x, first.y - second.y)
}
