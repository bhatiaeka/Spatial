import AppKit
import SwiftUI

@MainActor
protocol HUDPresenting {
    func setVisible(_ isVisible: Bool)
    func follow(_ app: FrontmostApp)
    func show(_ state: EngineState)
    func show(_ reading: HandReading)
}

/// Shows the HUD in a click-through panel at the bottom right of the active screen.
@MainActor
final class HUDPanelController: HUDPresenting {
    private static let screenMargin = 16.0

    private let model: HUDModel
    private var panel: NSPanel?
    private var followedApp: FrontmostApp?

    init(model: HUDModel) {
        self.model = model
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reposition() }
        }
    }

    func setVisible(_ isVisible: Bool) {
        guard isVisible else {
            // AppKit keeps a closed panel alive for a while, and its content would go on drawing.
            panel?.contentView = nil
            panel?.close()
            panel = nil
            return
        }
        guard panel == nil else { return }
        panel = makePanel()
        reposition()
        panel?.orderFrontRegardless()
    }

    func follow(_ app: FrontmostApp) {
        followedApp = app
        reposition()
    }

    func show(_ state: EngineState) {
        model.show(state)
    }

    func show(_ reading: HandReading) {
        guard panel != nil else { return }
        let wasHandVisible = model.isHandVisible
        model.show(reading)
        // The front window can move to another screen without any notification, so check again each
        // time a hand appears.
        if !wasHandVisible, model.isHandVisible {
            reposition()
        }
    }

    private func reposition() {
        guard let panel,
              let screen = ActiveScreenLocator.screen(forProcess: followedApp?.processIdentifier) else { return }
        // `visibleFrame` leaves out the Dock and the menu bar.
        panel.setFrameOrigin(CGPoint(
            x: screen.visibleFrame.maxX - HUDView.size.width - Self.screenMargin,
            y: screen.visibleFrame.minY + Self.screenMargin
        ))
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: HUDView.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.contentView = NSHostingView(rootView: HUDView(model: model))
        return panel
    }
}
