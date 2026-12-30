import SwiftUI

@main
struct SpatialGestureApp: App {
    @State private var model: AppModel

    init() {
        let config = GestureConfig()
        let permissions = SystemPermissions()
        let handFrameSource = CameraCaptureSession(camera: BuiltInCamera.find(), config: config)
        let realPointerMonitor = RealPointerMonitor(config: config.pointing)
        let clickInjector = ClickInjector()
        let cursor = CursorAnimator(
            config: config.pointing,
            injector: CursorInjector(),
            realPointer: realPointerMonitor
        )
        let model = AppModel(
            engine: GestureEngine(
                config: config,
                pageScroller: ScrollAnimator(config: config, injector: ScrollInjector()),
                pageZoomer: ZoomAnimator(config: config, injector: ZoomInjector()),
                cursor: cursor
            ),
            handFrameSource: handFrameSource,
            capture: CaptureController(
                config: config,
                source: handFrameSource,
                requestCameraAccess: permissions.requestCamera
            ),
            typingMonitor: TypingMonitor(),
            realPointerMonitor: realPointerMonitor,
            cursor: cursor,
            clicker: TapClicker(
                config: config.clicking,
                cursor: cursor,
                windows: WindowFinder(),
                clicks: clickInjector
            ),
            interruptionMonitor: CaptureInterruptionMonitor(camera: BuiltInCamera.find()),
            frontmostAppMonitor: FrontmostAppMonitor(),
            permissions: permissions,
            hud: HUDPanelController(model: HUDModel(config: config)),
            settings: .standard
        )
        // Quitting in the middle of a click would leave the button down.
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: nil
        ) { _ in
            clickInjector.close()
        }
        _model = State(initialValue: model)
        model.start()
    }

    var body: some Scene {
        MenuBarExtra("SpatialGesture", systemImage: model.menuBarSymbolName) {
            MenuBarContent(model: model)
        }
    }
}
