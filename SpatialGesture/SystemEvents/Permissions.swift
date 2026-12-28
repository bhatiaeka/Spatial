@preconcurrency import ApplicationServices
import AVFoundation
import AppKit

enum Permission: CaseIterable, Sendable {
    case camera, accessibility
}

@MainActor
protocol PermissionChecking {
    func isGranted(_ permission: Permission) -> Bool
    /// Asks the first time, then returns the user's earlier answer.
    func requestCamera() async -> Bool
    /// Shows the macOS prompt that adds the app to the Accessibility list. The user still has to turn it on.
    func requestAccessibility()
    func openSettings(for permission: Permission)
}

struct SystemPermissions: PermissionChecking {
    func isGranted(_ permission: Permission) -> Bool {
        switch permission {
        case .camera: AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        case .accessibility: AXIsProcessTrusted()
        }
    }

    func requestCamera() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    func openSettings(for permission: Permission) {
        let pane = switch permission {
        case .camera: "Privacy_Camera"
        case .accessibility: "Privacy_Accessibility"
        }
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }
}
