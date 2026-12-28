import SwiftUI

struct HandWireframe: View {
    let model: HUDModel

    var body: some View {
        if model.isHandVisible {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                Canvas { context, size in
                    guard let landmarks = model.handMotion.frameLandmarks(at: timeline.date) else { return }
                    draw(landmarks, in: context, size: size)
                }
            }
        }
    }

    private func draw(_ landmarks: HandLandmarks, in context: GraphicsContext, size: CGSize) {
        // Frame space is measured in frame heights from the bottom left; the canvas starts at the top left.
        let points = HandJoint.allCases.map { joint in
            landmarks[joint].map { CGPoint(x: $0.x * size.height, y: (1 - $0.y) * size.height) }
        }
        var bones = Path()
        for chain in HandJoint.fingerChains {
            for (inner, outer) in zip(chain, chain.dropFirst()) {
                guard let start = points[inner.rawValue], let end = points[outer.rawValue] else { continue }
                bones.move(to: start)
                bones.addLine(to: end)
            }
        }
        var keypoints = Path()
        for point in points.compactMap(\.self) {
            keypoints.addEllipse(in: CGRect(x: point.x - 2.5, y: point.y - 2.5, width: 5, height: 5))
        }
        // The panel is transparent, so a dark edge keeps the hand visible over white windows.
        context.stroke(bones, with: .color(.black.opacity(0.35)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        let color = model.engineState.wireframeColor
        context.stroke(bones, with: .color(color.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        context.fill(keypoints, with: .color(color))
    }
}

private extension EngineState {
    var wireframeColor: Color {
        switch self {
        case .pausedByUser, .interrupted, .idle: Color(white: 0.55)
        case .armed: Color(red: 0.45, green: 0.95, blue: 1.0)
        case .activeContinuous: Color(red: 0.3, green: 1.0, blue: 0.4)
        case .suppressedByTyping: Color(red: 0.85, green: 0.62, blue: 0.25)
        }
    }
}
