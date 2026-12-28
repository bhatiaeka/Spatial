import Foundation
import Observation

@MainActor
@Observable
final class HUDModel {
    private(set) var engineState: EngineState = .pausedByUser
    private(set) var isHandVisible = false
    let activeZone: CGRect
    /// Not observed: the wireframe reads it on every drawn frame, so observing it would redraw twice.
    @ObservationIgnored private(set) var handMotion: HandFrameInterpolator

    private let handExpiry: Duration
    @ObservationIgnored private var lastHandTime = ContinuousClock.now
    @ObservationIgnored private var expiryTask: Task<Void, Never>?

    init(config: GestureConfig) {
        activeZone = config.activeZone
        handExpiry = .seconds(config.maxReadingGapSeconds)
        handMotion = HandFrameInterpolator(maximumGapSeconds: config.maxReadingGapSeconds)
    }

    func show(_ state: EngineState) {
        engineState = state
        if !state.isCameraNeeded {
            hideHand()
        }
    }

    /// The hand stays until none has been seen for a moment. One missed detection does not blink it
    /// off, and a camera that stops sending frames does not leave it frozen on screen.
    func show(_ reading: HandReading) {
        guard case .hand(let frame) = reading, engineState.isCameraNeeded else { return }
        handMotion.add(frame, receivedAt: .now)
        lastHandTime = .now
        guard !isHandVisible else { return }
        isHandVisible = true
        expiryTask = Task { await hideHandOnceExpired() }
    }

    private func hideHandOnceExpired() async {
        while ContinuousClock.now < lastHandTime + handExpiry {
            do {
                try await Task.sleep(until: lastHandTime + handExpiry)
            } catch {
                return
            }
        }
        hideHand()
    }

    private func hideHand() {
        expiryTask?.cancel()
        handMotion.clear()
        if isHandVisible {
            isHandVisible = false
        }
    }
}
