import Foundation
import Synchronization
import Testing

/// These run on the real screen refresh, with an injector that only records.
@Suite(.timeLimit(.minutes(1)))
struct ZoomAnimatorTests {
    private let injector = RecordingInjector()
    private let animator: ZoomAnimator

    init() {
        animator = ZoomAnimator(config: GestureConfig(), injector: injector)
    }

    @Test func everyZoomBeginsChangesAndEndsOnce() async throws {
        for factor in [2.0, 0.5] {
            let earlierPhaseCount = injector.phases.count
            animator.follow(ZoomMovement(logFactor: log(factor)))
            while injector.phases.count == earlierPhaseCount || injector.phases.last != .ended {
                try await Task.sleep(for: .milliseconds(5))
            }
            let phases = injector.phases.dropFirst(earlierPhaseCount)
            #expect(phases.count > 2)
            #expect(phases.first == .began)
            #expect(phases.dropFirst().dropLast().allSatisfy { $0 == .changed })
        }
        #expect(abs(injector.totalFactor - 1) < 0.001)
    }

    @Test func aStrokeSoonAfterAnotherContinuesTheSameZoom() async throws {
        animator.follow(ZoomMovement(logFactor: log(2)))
        while abs(injector.totalFactor - 2) > 0.001 {
            try await Task.sleep(for: .milliseconds(5))
        }
        try await Task.sleep(for: .milliseconds(100))
        animator.follow(ZoomMovement(logFactor: -log(2)))
        while injector.phases.last != .ended {
            try await Task.sleep(for: .milliseconds(5))
        }

        #expect(abs(injector.totalFactor - 1) < 0.001)
        #expect(injector.phases.count { $0 == .began } == 1)
        #expect(injector.phases.count { $0 == .ended } == 1)
    }

    @Test func stoppingEndsTheZoomAtOnce() async throws {
        animator.follow(ZoomMovement(logFactor: log(2), glideLogFactorPerSecond: 2))
        while injector.totalFactor == 1 {
            try await Task.sleep(for: .milliseconds(2))
        }
        animator.stop()
        let phasesWhenStopped = injector.phases
        #expect(phasesWhenStopped.last == .ended)
        try await Task.sleep(for: .milliseconds(100))

        #expect(injector.phases == phasesWhenStopped)
    }

    @Test func stoppingWithoutAZoomSendsNothing() {
        animator.stop()

        #expect(injector.phases.isEmpty)
    }
}

private final class RecordingInjector: ZoomInjecting {
    private let events = Mutex<[(phase: ZoomPhase, magnification: Double)]>([])

    var phases: [ZoomPhase] { events.withLock { $0.map(\.phase) } }
    var totalFactor: Double { events.withLock { $0.reduce(1) { $0 * (1 + $1.magnification) } } }

    func send(_ phase: ZoomPhase, magnification: Double) {
        events.withLock { $0.append((phase, magnification)) }
    }
}
