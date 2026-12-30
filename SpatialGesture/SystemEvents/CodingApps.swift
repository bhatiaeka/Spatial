extension FrontmostApp {
    private static let codingBundleIdentifiers: Set<String> = [
        "com.apple.dt.Xcode",
        "com.microsoft.VSCode",
        // Cursor
        "com.todesktop.230313mzl4w4u92",
        "com.apple.Terminal",
        "com.googlecode.iterm2"
    ]

    /// Whether an accidental gesture would be disruptive here, so gestures are off unless the user turns them on.
    var isCodingApp: Bool {
        bundleIdentifier.map(Self.codingBundleIdentifiers.contains) ?? false
    }
}
