import Foundation
import Synchronization

protocol PageZooming: Sendable {
    /// A factor above 1 enlarges.
    func zoom(by factor: Double)
    /// Stops at once.
    func stop()
}

/// Zooms the app in front on every screen refresh while the fingers move.
///
/// Apps sharpen the page only when a zoom ends, so it ends whenever the fingers rest instead of lasting as long
/// as the pose.
final class ZoomAnimator: PageZooming {
    private struct Zoom {
        var motion: ZoomMotion
        var hasBegun = false
    }

    private let zoom: Mutex<Zoom>
    private let injector: any ZoomInjecting
    @MainActor private lazy var refreshes = ScreenRefreshes { [weak self] elapsedSeconds in
        self?.zoom(afterSeconds: elapsedSeconds) ?? false
    }

    init(config: GestureConfig, injector: any ZoomInjecting) {
        zoom = Mutex(Zoom(motion: ZoomMotion(config: config)))
        self.injector = injector
    }

    func zoom(by factor: Double) {
        zoom.withLock { $0.motion.zoom(by: factor) }
        Task { @MainActor in refreshes.start() }
    }

    func stop() {
        zoom.withLock { zoom in
            zoom.motion.stop()
            endIfAtRest(&zoom)
        }
    }

    /// Returns whether the page is still zooming.
    private func zoom(afterSeconds elapsedSeconds: TimeInterval) -> Bool {
        // Sending under the lock means nothing can zoom once `stop()` has returned.
        zoom.withLock { zoom in
            guard !zoom.motion.isAtRest else { return false }
            if !zoom.hasBegun {
                injector.send(.began, magnification: 0)
                zoom.hasBegun = true
            }
            injector.send(.changed, magnification: zoom.motion.advance(bySeconds: elapsedSeconds))
            endIfAtRest(&zoom)
            return !zoom.motion.isAtRest
        }
    }

    private func endIfAtRest(_ zoom: inout Zoom) {
        guard zoom.hasBegun, zoom.motion.isAtRest else { return }
        injector.send(.ended, magnification: 0)
        zoom.hasBegun = false
    }
}
