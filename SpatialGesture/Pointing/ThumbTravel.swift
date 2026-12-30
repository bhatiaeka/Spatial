import Foundation
import simd

/// Whether the thumb itself moved before the fingertips touched (G5). A bent index finger can touch a resting thumb.
struct ThumbTravel: Sendable {
    /// Stays true until the fingertips part.
    private(set) var hasMovedToTouch = false

    private let config: PointingConfig
    /// Seen from the index knuckle, in hand lengths.
    private var recentPlaces: [(time: Date, place: SIMD2<Double>)] = []

    init(config: PointingConfig) {
        self.config = config
    }

    mutating func update(with hand: HandFrame?, isTouching: Bool, at time: Date) {
        // The range also excludes negative values, which mean the system clock was set back.
        recentPlaces.removeAll { !(0...config.thumbMemorySeconds).contains(time.timeIntervalSince($0.time)) }
        if !isTouching {
            hasMovedToTouch = false
        }
        guard let landmarks = hand?.handSpace?.landmarks, let thumbTip = landmarks[.thumbTip],
              let knuckle = landmarks[.indexMCP] else { return }
        let place = thumbTip - knuckle
        let hasMoved = recentPlaces.contains { simd_distance($0.place, place) >= config.minThumbTravelToTouch }
        if isTouching, hasMoved {
            hasMovedToTouch = true
        }
        recentPlaces.append((time, place))
    }
}
