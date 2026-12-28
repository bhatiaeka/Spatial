import SwiftUI

/// The corner preview: the camera's whole view, with the active zone, the hand and the current state.
struct HUDView: View {
    /// 16:9 like the 720p camera frame, so frame space maps onto it without distortion.
    static let size = CGSize(width: 320, height: 180)

    let model: HUDModel

    var body: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                ZoneBrackets(zone: model.activeZone)
                    .stroke(.black.opacity(0.2), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                ZoneBrackets(zone: model.activeZone)
                    .stroke(.white.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .opacity(model.engineState == .idle ? 1 : 0)
            .animation(.easeOut(duration: 0.3), value: model.engineState == .idle)
            HandWireframe(model: model)
            Text(model.engineState.title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 6)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

/// Four corner marks around the active zone, given as a bottom-left-origin fraction of the frame.
private struct ZoneBrackets: Shape {
    let zone: CGRect

    func path(in rect: CGRect) -> Path {
        let armLength = 14.0
        // Inset by half the widest line so marks on the frame's edge are not cut off.
        let corners = CGRect(
            x: rect.width * zone.minX,
            y: rect.height * (1 - zone.maxY),
            width: rect.width * zone.width,
            height: rect.height * zone.height
        ).insetBy(dx: 2, dy: 2)

        var path = Path()
        for (x, inwardX) in [(corners.minX, armLength), (corners.maxX, -armLength)] {
            for (y, inwardY) in [(corners.minY, armLength), (corners.maxY, -armLength)] {
                path.move(to: CGPoint(x: x + inwardX, y: y))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y + inwardY))
            }
        }
        return path
    }
}
