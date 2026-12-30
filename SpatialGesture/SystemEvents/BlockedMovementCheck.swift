import CoreGraphics
import Foundation

/// Notices when macOS drops the app's movements although Accessibility looks granted (S4).
struct BlockedMovementCheck: Sendable {
    /// The result of the latest check. Stays when the finger is gone, so that the menu can still show it.
    private(set) var isBlocked = false

    private let config: PointingConfig
    /// Where the cursor should have been lately. The first place can be old: it held until the second was sent.
    private var places: [(time: TimeInterval, position: CGPoint)] = []
    private var start = CGPoint.zero
    private var latestCheck = -TimeInterval.infinity

    init(config: PointingConfig) {
        self.config = config
    }

    mutating func begin(at position: CGPoint, time: TimeInterval) {
        start = position
        expectCursor(at: position, since: time)
    }

    mutating func expectCursor(at position: CGPoint, since time: TimeInterval) {
        places.append((time, position))
        while places.count > 1, places[1].time <= time - config.longestCursorLagSeconds {
            places.removeFirst()
        }
    }

    func isDue(at time: TimeInterval) -> Bool {
        time - latestCheck >= config.blockedCheckIntervalSeconds
    }

    mutating func check(reportedPosition: CGPoint, at time: TimeInterval) {
        latestCheck = time
        if places.allSatisfy({ isFar($0.position, from: reportedPosition) }) {
            isBlocked = true
        } else if isFar(reportedPosition, from: start) {
            // Near the start, a blocked cursor is where it should be, too.
            isBlocked = false
        }
    }

    private func isFar(_ position: CGPoint, from other: CGPoint) -> Bool {
        hypot(position.x - other.x, position.y - other.y) > config.maxCursorDeviation
    }
}
