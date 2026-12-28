import Foundation
import SwiftUI

/// The page's movement between camera frames: it follows the finger smoothly, and after a fast swipe
/// glides on when the finger slows down faster than the glide does.
struct ScrollMotion: Sendable {
    var isAtRest: Bool { pixelsBehind == 0 && glideVelocity == 0 }

    private let followSpring: Spring
    private let glideDecaySeconds: TimeInterval
    private let endPixelsPerSecond: Double
    /// Distance the finger has moved that the page has not followed yet.
    private var pixelsBehind = 0.0
    private var followVelocity = 0.0
    private var glideVelocity = 0.0
    /// The fraction of a pixel left over from earlier steps.
    private var unsentPixels = 0.0

    init(config: GestureConfig) {
        followSpring = Spring(duration: config.scroll.followSeconds, bounce: 0)
        glideDecaySeconds = config.scroll.glideDecaySeconds
        endPixelsPerSecond = config.scroll.glideEndPixelsPerSecond
    }

    mutating func stop() {
        (pixelsBehind, followVelocity, glideVelocity, unsentPixels) = (0, 0, 0, 0)
    }

    mutating func follow(_ movement: PageMovement) {
        if movement.pixels * glideVelocity < 0 {
            stop()
        }
        pixelsBehind += movement.pixels
        if movement.glidePixelsPerSecond > abs(glideVelocity) {
            glideVelocity = movement.pixels < 0 ? -movement.glidePixelsPerSecond : movement.glidePixelsPerSecond
        }
    }

    /// Returns the whole pixels to scroll for this display frame.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Int32 {
        var step = 0.0
        followSpring.update(value: &step, velocity: &followVelocity, target: pixelsBehind, deltaTime: elapsedSeconds)
        pixelsBehind -= step
        if abs(pixelsBehind) < 0.5, abs(followVelocity) < endPixelsPerSecond {
            step += pixelsBehind
            (pixelsBehind, followVelocity) = (0, 0)
        }

        glideVelocity *= exp(-elapsedSeconds / glideDecaySeconds)
        let glideStep = glideVelocity * elapsedSeconds
        if abs(glideStep) > abs(step) {
            step = glideStep
        }
        if abs(glideVelocity) < endPixelsPerSecond {
            glideVelocity = 0
        }

        unsentPixels += step
        let wholePixels = unsentPixels.rounded(.towardZero)
        unsentPixels -= wholePixels
        return Int32(wholePixels)
    }
}
