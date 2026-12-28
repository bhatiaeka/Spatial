import Foundation

/// Recognizes the pull with which people often zoom out: the fingers snap shut while the whole hand jerks upward.
///
/// Fingers that only move back after zooming in can close just as fast, but the hand then stays where it is.
struct ZoomOutPullDetector: Sendable {
    struct Pull: Sendable {
        /// How far apart the fingertips were before, in hand lengths.
        let startingDistance: Double
        /// In hand lengths per second.
        let speed: Double
    }

    private struct Sample {
        let time: Date
        let fingertipDistance: Double
        /// In frame heights, upward.
        let palmHeight: Double
    }

    private let config: ZoomConfig
    private var samples: [Sample] = []

    init(config: ZoomConfig) {
        self.config = config
    }

    /// Returns the pull that has just closed the fingers. The hand can rise a little longer than the fingers move, so
    /// the same pull may be returned for a few frames. `handLength` is in frame heights.
    mutating func pull(
        closingTo fingertipDistance: Double,
        palmHeight: Double,
        handLength: Double,
        at time: Date
    ) -> Pull? {
        samples.removeAll { time.timeIntervalSince($0.time) > config.pullMemorySeconds }
        samples.append(Sample(time: time, fingertipDistance: fingertipDistance, palmHeight: palmHeight))
        guard fingertipDistance <= config.maxTouchingDistance,
              let lastApart = samples.lastIndex(where: { $0.fingertipDistance >= config.minApartDistance }),
              let touch = samples[lastApart...].first(where: { $0.fingertipDistance <= config.maxTouchingDistance }),
              time.timeIntervalSince(touch.time) <= config.pullEndSeconds else { return nil }

        // The hand often starts to rise before the fingers close, but not before they were apart.
        let spreadEnd = samples[..<lastApart].lastIndex { $0.fingertipDistance < config.minApartDistance } ?? -1
        let pull = samples[(spreadEnd + 1)...].filter {
            samples[lastApart].time.timeIntervalSince($0.time) <= config.pullLeadSeconds
        }
        let closingSpeeds = zip(pull, pull.dropFirst()).map { start, end in
            (start.fingertipDistance - end.fingertipDistance) / end.time.timeIntervalSince(start.time)
        }
        guard let startingDistance = pull.map(\.fingertipDistance).max(),
              let lowestPalmHeight = pull.map(\.palmHeight).min(),
              let speed = closingSpeeds.max(),
              speed >= config.minPullSpeed,
              palmHeight - lowestPalmHeight >= config.minPullRise * handLength else { return nil }
        return Pull(startingDistance: startingDistance, speed: speed)
    }
}
