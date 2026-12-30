import Foundation

enum PointerMonitorError: Error, Equatable, Sendable {
    /// Before the first start, and while tracking is off.
    case notWatching
    case notPermitted
    case turnedOffBySystem
}

enum RealPointerState: Equatable, Sendable {
    /// `useCount` grows with every use, so that a short press between two checks is noticed too.
    case free(useCount: Int)
    case inUse
    case unavailable(PointerMonitorError)
}

/// What the real trackpad or mouse did lately, and whether the finger may move the cursor again (T2, T3).
struct PointerUse: Sendable {
    enum Input: Equatable, Sendable {
        case moved(points: Double)
        case pressed(button: Int)
        case released(button: Int)
        case scrolled
        /// macOS did not show for a moment what happened.
        case missed(buttonsDown: Set<Int>)
    }

    private struct Use {
        let time: TimeInterval
        let movedPoints: Double
    }

    private struct Press {
        /// Includes the movement just before it.
        let since: TimeInterval
        var movedPoints: Double
    }

    /// `nil` while every use is seen. Without that, the pointer is never free.
    var error: PointerMonitorError?

    private let config: PointingConfig
    private var uses: [Use] = []
    private var useCount = 0
    private var buttonsDown: Set<Int> = []
    private var press: Press?

    init(config: PointingConfig, error: PointerMonitorError? = nil) {
        self.config = config
        self.error = error
    }

    mutating func add(_ input: Input, at time: TimeInterval) {
        useCount += 1
        uses.removeAll { time - $0.time > config.waitAfterRealPointerSeconds }
        switch input {
        case .moved(let points):
            press?.movedPoints += points
            uses.append(Use(time: time, movedPoints: points))
        case .pressed(let button):
            if buttonsDown.isEmpty {
                let since = time - config.beforePressSeconds
                let movedPoints = uses.filter { $0.time >= since }.reduce(0) { $0 + $1.movedPoints }
                press = Press(since: since, movedPoints: movedPoints)
            }
            buttonsDown.insert(button)
            uses.append(Use(time: time, movedPoints: 0))
        case .released(let button):
            buttonsDown.remove(button)
            uses.append(Use(time: time, movedPoints: 0))
            endPress()
        case .scrolled:
            press?.movedPoints = .infinity
            uses.append(Use(time: time, movedPoints: .infinity))
        case .missed(let buttonsDown):
            self.buttonsDown = buttonsDown
            press = nil
            uses.append(Use(time: time, movedPoints: .infinity))
        }
    }

    func state(at time: TimeInterval) -> RealPointerState {
        if let error { return .unavailable(error) }
        let hasJustBeenUsed = uses.contains { time - $0.time < config.waitAfterRealPointerSeconds }
        return buttonsDown.isEmpty && !hasJustBeenUsed ? .free(useCount: useCount) : .inUse
    }

    /// A press that hardly moved the cursor was only a press, so the finger may go on at once.
    private mutating func endPress() {
        guard buttonsDown.isEmpty, let press else { return }
        self.press = nil
        guard press.movedPoints < config.maxMovementOfPress else { return }
        uses.removeAll { $0.time >= press.since }
    }
}
