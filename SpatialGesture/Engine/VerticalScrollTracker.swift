/// Turns vertical wrist movement in frame space into whole pixels to scroll.
struct VerticalScrollTracker: Sendable {
    private struct Anchor {
        let trackedHandID: Int
        var wristHeight: Double
    }

    private let config: GestureConfig
    /// Follows the wrist one deadzone behind, so slow movement adds up and a still hand's jitter does
    /// not. It only advances by whole pixels sent, which carries fractions over to the next frame.
    private var anchor: Anchor?

    init(config: GestureConfig) {
        self.config = config
    }

    /// Positive when the wrist moved up. The first call for a hand only marks where it starts.
    mutating func pixels(following hand: HandFrame) -> Int32 {
        guard let wristHeight = hand.frameLandmarks[.wrist]?.y else { return 0 }
        guard let anchor, anchor.trackedHandID == hand.trackedHandID else {
            self.anchor = Anchor(trackedHandID: hand.trackedHandID, wristHeight: wristHeight)
            return 0
        }
        let offset = wristHeight - anchor.wristHeight
        let movementPastDeadzone = offset - min(max(offset, -config.scrollDeadzone), config.scrollDeadzone)
        let pixels = (movementPastDeadzone * config.scrollPixelsPerFrameHeight).rounded(.towardZero)
        self.anchor?.wristHeight += pixels / config.scrollPixelsPerFrameHeight
        return Int32(pixels)
    }
}
