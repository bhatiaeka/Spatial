import CoreGraphics
import Synchronization

/// Windows that do not exist. The same owner everywhere.
final class SimulatedWindows: WindowFinding {
    private struct State {
        var owner: WindowOwner? = .otherApp
        var questionCount = 0
        var changes: [Int: @Sendable () async -> Void] = [:]
    }

    private let state = Mutex(State())

    var questionCount: Int { state.withLock { $0.questionCount } }

    func setOwner(_ owner: WindowOwner?) {
        state.withLock { $0.owner = owner }
    }

    /// Something that happens while macOS still thinks about this question. The first one is 1.
    func during(question number: Int, _ change: @escaping @Sendable () async -> Void) {
        state.withLock { $0.changes[number] = change }
    }

    func owner(ofWindowAt place: CGPoint) async -> WindowOwner? {
        let change = state.withLock { state in
            state.questionCount += 1
            return state.changes[state.questionCount]
        }
        await change?()
        return state.withLock { $0.owner }
    }
}

/// Only remembers what would be sent.
final class SimulatedClicks: Clicking {
    private struct State {
        var places: [CGPoint] = []
        var releaseCount = 0
        var isBroken = false
        var whileDown: (@Sendable () async -> Void)?
    }

    private let state = Mutex(State())

    /// Of every press.
    var places: [CGPoint] { state.withLock { $0.places } }
    var releaseCount: Int { state.withLock { $0.releaseCount } }

    /// As if macOS could not make the events.
    func setBroken(_ isBroken: Bool) {
        state.withLock { $0.isBroken = isBroken }
    }

    func setWhileDown(_ action: @escaping @Sendable () async -> Void) {
        state.withLock { $0.whileDown = action }
    }

    func click(at position: CGPoint) async throws(ClickError) {
        guard !state.withLock({ $0.isBroken }) else { throw .eventNotMade }
        let whileDown = state.withLock { state in
            state.places.append(position)
            return state.whileDown
        }
        await whileDown?()
        state.withLock { $0.releaseCount += 1 }
    }
}
