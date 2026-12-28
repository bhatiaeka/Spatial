import Foundation

enum EngineState: Equatable, Sendable {
    /// Turned off from the menu bar. The camera is stopped.
    case pausedByUser
    /// The camera is unavailable or in use elsewhere, or the display is asleep. The camera is stopped.
    case interrupted
    case suppressedByTyping(until: Date)
    /// No hand is ready: none detected, outside the active zone, or too far from the camera.
    case idle
    case armed

    var isCameraNeeded: Bool {
        switch self {
        case .pausedByUser, .interrupted: false
        case .suppressedByTyping, .idle, .armed: true
        }
    }
}
