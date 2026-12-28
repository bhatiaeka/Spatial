import Foundation
import simd

struct OneEuroParameters: Equatable, Sendable {
    /// Cutoff at rest. Lower removes more jitter from a still hand.
    var minCutoffHz: Double
    /// Cutoff gained per unit of speed (frame heights per second). Higher reduces lag in fast motion.
    var beta: Double
    /// Cutoff for the speed estimate itself.
    var derivativeCutoffHz: Double
}

/// One Euro Filter (Casiez, Roussel and Vogel, CHI 2012), applied to x and y independently.
struct OneEuroFilter: Sendable {
    private struct Sample {
        let position: SIMD2<Double>
        let velocity: SIMD2<Double>
        let time: Date
    }

    private let parameters: OneEuroParameters
    /// After a longer gap the point may be anywhere, so its old position must not drag the new one.
    private let maximumGapSeconds: TimeInterval
    private var previous: Sample?

    init(parameters: OneEuroParameters, maximumGapSeconds: TimeInterval) {
        self.parameters = parameters
        self.maximumGapSeconds = maximumGapSeconds
    }

    mutating func smooth(_ position: SIMD2<Double>, at time: Date) -> SIMD2<Double> {
        // The range also excludes negative values, which mean the system clock was set back.
        guard let previous,
              case let elapsedSeconds = time.timeIntervalSince(previous.time),
              (0...maximumGapSeconds).contains(elapsedSeconds) else {
            self.previous = Sample(position: position, velocity: .zero, time: time)
            return position
        }
        guard elapsedSeconds > 0 else { return previous.position }

        let rawVelocity = (position - previous.position) / elapsedSeconds
        let velocityWeight = Self.weight(
            cutoffHz: SIMD2(repeating: parameters.derivativeCutoffHz),
            elapsedSeconds: elapsedSeconds
        )
        let velocity = simd_mix(previous.velocity, rawVelocity, velocityWeight)

        let positionWeight = Self.weight(
            cutoffHz: parameters.minCutoffHz + parameters.beta * simd_abs(velocity),
            elapsedSeconds: elapsedSeconds
        )
        let smoothed = simd_mix(previous.position, position, positionWeight)
        self.previous = Sample(position: smoothed, velocity: velocity, time: time)
        return smoothed
    }

    /// Weight of the newest sample in a first-order low-pass filter with the given cutoff.
    private static func weight(cutoffHz: SIMD2<Double>, elapsedSeconds: Double) -> SIMD2<Double> {
        let timeConstantSeconds = 1.0 / (2.0 * .pi * cutoffHz)
        return 1.0 / (1.0 + timeConstantSeconds / elapsedSeconds)
    }
}
