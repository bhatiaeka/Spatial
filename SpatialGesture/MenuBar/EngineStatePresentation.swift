extension EngineState {
    var title: String {
        switch self {
        case .pausedByUser: "Disabled"
        case .interrupted: "Interrupted"
        case .suppressedByTyping: "Typing Paused"
        case .idle: "Idle"
        case .armed: "Armed"
        case .activeContinuous(.verticalScroll): "Scrolling"
        case .activeContinuous(.zoom): "Zooming"
        }
    }

    /// The pause only replaces the two states that look as if a scroll or zoom could start.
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
