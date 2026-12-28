import AppKit

struct FrontmostApp: Equatable, Sendable {
    let name: String
    let bundleIdentifier: String?
    let processIdentifier: pid_t
}

@MainActor
protocol FrontmostAppMonitoring {
    /// Emits the current app first, then every change.
    var frontmostApps: AsyncStream<FrontmostApp> { get }
}

@MainActor
final class FrontmostAppMonitor: FrontmostAppMonitoring {
    let frontmostApps: AsyncStream<FrontmostApp>

    init() {
        let (frontmostApps, continuation) = AsyncStream<FrontmostApp>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.frontmostApps = frontmostApps
        if let current = FrontmostApp(NSWorkspace.shared.frontmostApplication) {
            continuation.yield(current)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { notification in
            let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let app = FrontmostApp(application) else { return }
            continuation.yield(app)
        }
    }
}

private extension FrontmostApp {
    init?(_ application: NSRunningApplication?) {
        guard let application, let name = application.localizedName else { return nil }
        self.init(
            name: name,
            bundleIdentifier: application.bundleIdentifier,
            processIdentifier: application.processIdentifier
        )
    }
}
