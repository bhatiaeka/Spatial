import Foundation

/// The page's zoom between camera frames.
struct ZoomMotion: Sendable {
    var isAtRest: Bool { motion.isAtRest }

    private var motion: GlideMotion

    init(config: GestureConfig) {
        motion = GlideMotion(
            followSeconds: config.zoom.followSeconds,
            glideDecaySeconds: config.zoom.glideDecaySeconds,
            restingLimits: .init(distance: 0.001, speed: config.zoom.glideEndLogFactorPerSecond)
        )
    }

    mutating func stop() {
        motion.stop()
    }

    mutating func follow(_ movement: ZoomMovement) {
        motion.follow(movement.logFactor, glideSpeed: movement.glideLogFactorPerSecond)
    }

    /// Returns the magnification for this display frame: 0.1 enlarges by a tenth of the current size.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Double {
        exp(motion.advance(bySeconds: elapsedSeconds)) - 1
    }
}
