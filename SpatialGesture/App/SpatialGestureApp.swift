import SwiftUI

@main
struct SpatialGestureApp: App {
    var body: some Scene {
        MenuBarExtra("SpatialGesture", systemImage: "hand.raised.slash") {
            Button("Quit SpatialGesture") { NSApplication.shared.terminate(nil) }
        }
    }
}
