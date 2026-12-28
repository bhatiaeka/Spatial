import Foundation
import Synchronization

/// In natural logarithms of the size, so steps add up and zooming back out by the same distance cancels them.
struct ZoomMovement: Equatable, Sendable {
    /// Positive enlarges.
    var logFactor = 0.0
    /// How fast the zoom glides on in the same direction, never negative.
    var glideLogFactorPerSecond = 0.0
}

protocol PageZooming: Sendable {
    func follow(_ movement: ZoomMovement)
    /// Stops at once, including a glide.
    func stop()
}

/// Zooms the app in front on every screen refresh while a zoom or its glide lasts.
///
/// Apps sharpen the page only when a zoom ends, so it ends soon after the page rests instead of lasting as long as
/// the pose. It does not end at once, because Chrome ignores the first part of every zoom, up to a factor of 1.5.
/// Strokes in quick succession are one zoom, so only the first loses that part.
final class ZoomAnimator: PageZooming {
    private struct Zoom {
        var motion: ZoomMotion
        var hasBegun = false
        var restedSeconds: TimeInterval = 0
    }

    private let zoom: Mutex<Zoom>
    private let injector: any ZoomInjecting
    private let secondsAtRestBeforeEnd: TimeInterval
    @MainActor private lazy var refreshes = ScreenRefreshes { [weak self] elapsedSeconds in
        self?.zoom(afterSeconds: elapsedSeconds) ?? false
    }

    init(config: GestureConfig, injector: any ZoomInjecting) {
        zoom = Mutex(Zoom(motion: ZoomMotion(config: config)))
        self.injector = injector
        secondsAtRestBeforeEnd = config.zoom.secondsAtRestBeforeEnd
    }

    func follow(_ movement: ZoomMovement) {
        zoom.withLock { $0.motion.follow(movement) }
        Task { @MainActor in refreshes.start() }
    }

    func stop() {
        zoom.withLock { zoom in
            zoom.motion.stop()
            end(&zoom)
        }
    }

    /// Returns whether the zoom goes on.
    private func zoom(afterSeconds elapsedSeconds: TimeInterval) -> Bool {
        // Sending under the lock means nothing can zoom once `stop()` has returned.
        zoom.withLock { zoom in
            guard !zoom.motion.isAtRest else {
                zoom.restedSeconds += elapsedSeconds
                if zoom.restedSeconds >= secondsAtRestBeforeEnd {
                    end(&zoom)
                }
                return zoom.hasBegun
            }
            if !zoom.hasBegun {
                injector.send(.began, magnification: 0)
                zoom.hasBegun = true
            }
            zoom.restedSeconds = 0
            injector.send(.changed, magnification: zoom.motion.advance(bySeconds: elapsedSeconds))
            return true
        }
    }

    private func end(_ zoom: inout Zoom) {
        guard zoom.hasBegun else { return }
        injector.send(.ended, magnification: 0)
        zoom.hasBegun = false
    }
}
