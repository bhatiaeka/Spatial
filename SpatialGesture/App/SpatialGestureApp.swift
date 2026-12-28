import SwiftUI

@main
struct SpatialGestureApp: App {
    @State private var model: AppModel

    init() {
        let config = GestureConfig()
        let permissions = SystemPermissions()
        let handFrameSource = CameraCaptureSession(camera: BuiltInCamera.find(), config: config)
        let model = AppModel(
            engine: GestureEngine(
                config: config,
                pageScroller: ScrollAnimator(config: config, injector: ScrollInjector()),
                pageZoomer: ZoomAnimator(config: config, injector: ZoomInjector())
            ),
            handFrameSource: handFrameSource,
            capture: CaptureController(
                config: config,
                source: handFrameSource,
                requestCameraAccess: permissions.requestCamera
            ),
            typingMonitor: TypingMonitor(),
            interruptionMonitor: CaptureInterruptionMonitor(camera: BuiltInCamera.find()),
            frontmostAppMonitor: FrontmostAppMonitor(),
            permissions: permissions,
            hud: HUDPanelController(model: HUDModel(config: config)),
            settings: .standard
        )
        _model = State(initialValue: model)
        model.start()
    }

    var body: some Scene {
        MenuBarExtra("SpatialGesture", systemImage: model.menuBarSymbolName) {
            MenuBarContent(model: model)
        }
    }
}
