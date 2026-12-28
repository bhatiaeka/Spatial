import Foundation

enum RecentSpeed {
    /// How many camera frames the speed is measured over.
    static let sampleCount = 3

    /// The speed in the direction of the sign, or 0 without enough steps that all go that way. A point misplaced in
    /// one frame takes no two steps the same way.
    static func measure(_ samples: [(time: Date, position: Double)], towards direction: Double) -> Double {
        guard samples.count == sampleCount else { return 0 }
        let steps = zip(samples, samples.dropFirst()).map { start, end in (end.position - start.position) * direction }
        let elapsedSeconds = samples[sampleCount - 1].time.timeIntervalSince(samples[0].time)
        guard elapsedSeconds > 0, steps.allSatisfy({ $0 > 0 }) else { return 0 }
        return steps.reduce(0, +) / elapsedSeconds
    }
}
