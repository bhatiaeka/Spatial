import Foundation

enum ContinuousGesture: Equatable, Sendable {
    case scroll
    case zoom
    case point
}

enum EngineState: Equatable, Sendable {
    /// Turned off from the menu bar. The camera is stopped.
    case pausedByUser
    /// macOS interrupted the camera, the lid is closed, or the display is asleep. The camera is stopped.
    case interrupted
    case suppressedByTyping(until: Date)
    /// No hand is ready: none detected, outside the active zone, or too far from the camera.
    case idle
    case armed
    case activeContinuous(ContinuousGesture)

    var isCameraNeeded: Bool {
        switch self {
        case .pausedByUser, .interrupted: false
        case .suppressedByTyping, .idle, .armed, .activeContinuous: true
        }
    }
}
