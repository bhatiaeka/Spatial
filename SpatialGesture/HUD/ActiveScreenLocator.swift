import AppKit

enum ActiveScreenLocator {
    /// The screen showing the app's front window, or the main screen when it has none.
    @MainActor
    static func screen(forProcess processIdentifier: pid_t?) -> NSScreen? {
        guard let processIdentifier,
              let primaryScreen = NSScreen.screens.first,
              let windowBounds = frontWindowBounds(ofProcess: processIdentifier) else { return .main }
        let center = appKitCenter(ofQuartzBounds: windowBounds, primaryScreenHeight: primaryScreen.frame.height)
        return NSScreen.screens.first { $0.frame.contains(center) } ?? .main
    }

    /// Quartz measures down from the primary screen's top-left corner, AppKit up from its bottom-left.
    static func appKitCenter(ofQuartzBounds bounds: CGRect, primaryScreenHeight: CGFloat) -> CGPoint {
        CGPoint(x: bounds.midX, y: primaryScreenHeight - bounds.midY)
    }

    private static func frontWindowBounds(ofProcess processIdentifier: pid_t) -> CGRect? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        // Listed front to back. Layer 0 holds normal windows, not menus or overlays.
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] ?? []
        let frontWindow = windows.first {
            $0[kCGWindowOwnerPID] as? pid_t == processIdentifier && $0[kCGWindowLayer] as? Int == 0
        }
        guard let bounds = frontWindow?[kCGWindowBounds] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }
}
