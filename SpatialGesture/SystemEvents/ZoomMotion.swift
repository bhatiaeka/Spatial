import Foundation
import SwiftUI

/// The zoom between camera frames: it follows the fingers smoothly and stops with them.
struct ZoomMotion: Sendable {
    /// What is left is too little to see.
    private static let restingDistance = 0.001
    private static let restingVelocity = 0.01

    var isAtRest: Bool { distanceBehind == 0 }

    private let followSpring: Spring
    /// The logarithm of the factor that the page has not followed yet. Logarithms make zooming in and back out
    /// by the same finger distance cancel out, however the way is split into steps.
    private var distanceBehind = 0.0
    private var velocity = 0.0

    init(config: GestureConfig) {
        followSpring = Spring(duration: config.zoom.followSeconds, bounce: 0)
    }

    mutating func stop() {
        (distanceBehind, velocity) = (0, 0)
    }

    mutating func zoom(by factor: Double) {
        distanceBehind += log(factor)
    }

    /// Returns the magnification for this display frame: 0.1 enlarges by a tenth of the current size.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Double {
        var step = 0.0
        followSpring.update(value: &step, velocity: &velocity, target: distanceBehind, deltaTime: elapsedSeconds)
        distanceBehind -= step
        if abs(distanceBehind) < Self.restingDistance, abs(velocity) < Self.restingVelocity {
            step += distanceBehind
            stop()
        }
        return exp(step) - 1
    }
}
