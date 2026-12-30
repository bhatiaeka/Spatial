extension EngineState {
    var title: String {
        switch self {
        case .pausedByUser: "Disabled"
        case .interrupted: "Interrupted"
        case .suppressedByTyping: "Typing Paused"
        case .idle: "Idle"
        case .armed: "Armed"
        case .activeContinuous(.scroll): "Scrolling"
        case .activeContinuous(.zoom): "Zooming"
        case .activeContinuous(.point): "Pointing"
        }
    }

    /// The pause only replaces the two states that look as if a gesture could start.
    func title(isScrollPaused: Bool) -> String {
        switch self {
        case .idle, .armed: isScrollPaused ? "Scroll Paused" : title
        case .pausedByUser, .interrupted, .suppressedByTyping, .activeContinuous: title
        }
    }

    var menuBarSymbolName: String {
        switch self {
        case .pausedByUser: "hand.raised.slash"
        case .interrupted: "video.slash"
        case .suppressedByTyping: "keyboard"
        case .idle, .armed, .activeContinuous: "hand.raised.fill"
        }
    }
}

extension CaptureError {
    var message: String {
        switch self {
        case .cameraAccessDenied: "Camera access is off. Allow it, then reopen SpatialGesture."
        case .noBuiltInCamera: "No built-in camera found."
        case .cameraUnavailable(let reason): "Camera unavailable: \(reason)"
        case .handDetectionFailed(let reason): "Hand detection failed: \(reason)"
        }
    }
}

/// Why the finger cannot move the cursor, or the thumb cannot click, although everything looks allowed.
enum PointingProblem {
    case trackpadHidden
    case trackpadWatchTurnedOff
    case movementBlocked
    case clickFailed

    var message: String {
        switch self {
        case .trackpadHidden: "Pointing is off: allow Input Monitoring in System Settings, Privacy & Security."
        case .trackpadWatchTurnedOff: "Pointing is off: macOS stopped showing the trackpad. Turn tracking off and on."
        case .movementBlocked: "Pointing was blocked by macOS. Check Accessibility below."
        case .clickFailed: "macOS could not make the last click. Reopen SpatialGesture if this stays."
        }
    }
}
