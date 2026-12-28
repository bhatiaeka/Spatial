import Foundation
import SwiftUI

/// Movement between camera frames: it follows the fingers smoothly, and after a fast move glides on when they slow
/// down faster than the glide does.
struct GlideMotion: Sendable {
    /// Less than this is too little to see.
    struct RestingLimits: Sendable {
        let distance: Double
        let speed: Double
    }

    var isAtRest: Bool { distanceBehind == 0 && glideVelocity == 0 }

    private let followSpring: Spring
    private let glideDecaySeconds: TimeInterval
    private let restingLimits: RestingLimits
    /// What the fingers have moved and the page has not followed yet.
    private var distanceBehind = 0.0
    private var followVelocity = 0.0
    private var glideVelocity = 0.0

    init(followSeconds: TimeInterval, glideDecaySeconds: TimeInterval, restingLimits: RestingLimits) {
        followSpring = Spring(duration: followSeconds, bounce: 0)
        self.glideDecaySeconds = glideDecaySeconds
        self.restingLimits = restingLimits
    }

    mutating func stop() {
        (distanceBehind, followVelocity, glideVelocity) = (0, 0, 0)
    }

    func isGliding(against distance: Double) -> Bool {
        distance * glideVelocity < 0
    }

    /// The glide's speed is never negative. It goes the same way as the distance.
    mutating func follow(_ distance: Double, glideSpeed: Double) {
        if isGliding(against: distance) {
            stop()
        }
        distanceBehind += distance
        if glideSpeed > abs(glideVelocity) {
            glideVelocity = distance < 0 ? -glideSpeed : glideSpeed
        }
    }

    /// Returns how far to move for this display frame.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Double {
        var step = 0.0
        followSpring.update(value: &step, velocity: &followVelocity, target: distanceBehind, deltaTime: elapsedSeconds)
        distanceBehind -= step
        if abs(distanceBehind) < restingLimits.distance, abs(followVelocity) < restingLimits.speed {
            step += distanceBehind
            (distanceBehind, followVelocity) = (0, 0)
        }

        glideVelocity *= exp(-elapsedSeconds / glideDecaySeconds)
        let glideStep = glideVelocity * elapsedSeconds
        if abs(glideStep) > abs(step) {
            step = glideStep
        }
        if abs(glideVelocity) < restingLimits.speed {
            glideVelocity = 0
        }
        return step
    }
}
