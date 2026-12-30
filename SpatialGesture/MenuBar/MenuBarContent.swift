import SwiftUI

struct MenuBarContent: View {
    @Bindable var model: AppModel

    var body: some View {
        Text(model.statusLine)
        if let pointingProblem = model.pointingProblem {
            Text(pointingProblem.message)
        }
        Divider()
        Toggle("Enable Tracking", isOn: $model.isTrackingEnabled)
        Toggle("Show Wireframe HUD", isOn: $model.isHUDVisible)
        Toggle("Enable Gestures in Coding Apps", isOn: $model.areCodingAppGesturesEnabled)
        Divider()
        ForEach(Permission.allCases, id: \.self) { permission in
            Button("\(permission.title): \(model.grantedPermissions.contains(permission) ? "Allowed" : "Not Allowed")…") {
                model.openSettings(for: permission)
            }
        }
        Divider()
        Button("Quit SpatialGesture") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}

private extension Permission {
    var title: String {
        switch self {
        case .camera: "Camera"
        case .accessibility: "Accessibility"
        }
    }
}
