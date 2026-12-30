import AppKit

enum WindowOwner: Sendable {
    case codingApp
    case otherApp
}

protocol WindowFinding: Sendable {
    /// Who would get a click at this place. In Quartz points: origin at the top left of the main display. `nil` if
    /// macOS cannot say.
    func owner(ofWindowAt place: CGPoint) async -> WindowOwner?
}

/// Asks macOS (K7). This needs no permission, because it reads only the number of the app and not the window's title.
struct WindowFinder: WindowFinding {
    @MainActor
    func owner(ofWindowAt place: CGPoint) -> WindowOwner? {
        let appKitPlace = Self.appKitPlace(
            ofQuartzPlace: place,
            mainDisplayHeight: CGDisplayBounds(CGMainDisplayID()).height
        )
        // Leaves out windows that let clicks through, like the HUD.
        let windowNumber = NSWindow.windowNumber(at: appKitPlace, belowWindowWithWindowNumber: 0)
        guard windowNumber > 0 else { return nil }
        // The app's own open menu is missing in the window list below, seen on macOS 27.
        guard NSApplication.shared.window(withWindowNumber: windowNumber) == nil else { return .otherApp }
        let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(windowNumber)) as? [[String: Any]]
        guard let process = windows?.first?[kCGWindowOwnerPID as String] as? pid_t else { return nil }
        // Parts of macOS itself have no entry here. They are no coding apps.
        guard let app = NSRunningApplication(processIdentifier: process) else { return .otherApp }
        let isCodingApp = FrontmostApp(
            name: app.localizedName ?? "",
            bundleIdentifier: app.bundleIdentifier,
            processIdentifier: process
        ).isCodingApp
        return isCodingApp ? .codingApp : .otherApp
    }

    /// AppKit counts from the bottom of the main display, also on the other displays.
    static func appKitPlace(ofQuartzPlace place: CGPoint, mainDisplayHeight: Double) -> CGPoint {
        CGPoint(x: place.x, y: mainDisplayHeight - place.y)
    }
}
