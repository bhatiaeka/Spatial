import Foundation
import Synchronization

enum ScrollAxis: Sendable {
    case vertical
    case horizontal
}

struct PageMovement: Equatable, Sendable {
    var axis = ScrollAxis.vertical
    /// Positive reveals what is further down or further to the right.
    var pixels = 0.0
    /// How fast the page glides on in the same direction, never negative.
    var glidePixelsPerSecond = 0.0
}

protocol PageScrolling: Sendable {
    func follow(_ movement: PageMovement)
    /// Stops at once, including a glide.
    func stop()
}

/// Moves the page on every screen refresh while a scroll or its glide lasts.
final class ScrollAnimator: PageScrolling {
    private let motion: Mutex<ScrollMotion>
    private let injector: any ScrollInjecting
    @MainActor private lazy var refreshes = ScreenRefreshes { [weak self] elapsedSeconds in
        self?.scroll(afterSeconds: elapsedSeconds) ?? false
    }

    init(config: GestureConfig, injector: any ScrollInjecting) {
        motion = Mutex(ScrollMotion(config: config))
        self.injector = injector
    }

    func follow(_ movement: PageMovement) {
        motion.withLock { $0.follow(movement) }
        Task { @MainActor in refreshes.start() }
    }

    func stop() {
        motion.withLock { $0.stop() }
    }

    /// Returns whether the page is still moving.
    private func scroll(afterSeconds elapsedSeconds: TimeInterval) -> Bool {
        // Sending under the lock means nothing can scroll once `stop()` has returned.
        motion.withLock { motion in
            let pixels = motion.advance(bySeconds: elapsedSeconds)
            if pixels != 0 {
                injector.scroll(motion.axis, byPixels: pixels)
            }
            return !motion.isAtRest
        }
    }
}
