import Foundation

/// The page's movement between camera frames, in whole pixels. It never moves diagonally: a movement along the other
/// axis stops the page first.
struct ScrollMotion: Sendable {
    private(set) var axis = ScrollAxis.vertical
    var isAtRest: Bool { motion.isAtRest }

    private var motion: GlideMotion
    /// The fraction of a pixel left over from earlier steps.
    private var unsentPixels = 0.0

    init(config: GestureConfig) {
        motion = GlideMotion(
            followSeconds: config.scroll.followSeconds,
            glideDecaySeconds: config.scroll.glideDecaySeconds,
            restingLimits: .init(distance: 0.5, speed: config.scroll.glideEndPixelsPerSecond)
        )
    }

    mutating func stop() {
        motion.stop()
        unsentPixels = 0
    }

    mutating func follow(_ movement: PageMovement) {
        if movement.axis != axis {
            stop()
            axis = movement.axis
        } else if motion.isGliding(against: movement.pixels) {
            unsentPixels = 0
        }
        motion.follow(movement.pixels, glideSpeed: movement.glidePixelsPerSecond)
    }

    /// Returns the whole pixels to scroll for this display frame.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Int32 {
        unsentPixels += motion.advance(bySeconds: elapsedSeconds)
        let wholePixels = unsentPixels.rounded(.towardZero)
        unsentPixels -= wholePixels
        return Int32(wholePixels)
    }
}
