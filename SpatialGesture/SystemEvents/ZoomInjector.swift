import CoreGraphics

enum ZoomPhase: Int64, Sendable {
    case began = 1
    case changed = 2
    case ended = 4
}

protocol ZoomInjecting: Sendable {
    /// A magnification of 0.1 enlarges by a tenth of the current size.
    func send(_ phase: ZoomPhase, magnification: Double)
}

/// Sends trackpad zoom events to the app in front. macOS drops them without Accessibility access.
///
/// macOS has no documented way to do this. The type and fields below are the ones real trackpad zooms carry, so
/// a macOS update can break them.
struct ZoomInjector: ZoomInjecting {
    static let gestureEventType: UInt32 = 29
    static let gestureKindField: UInt32 = 110
    static let magnificationKind: Int64 = 8
    static let magnificationField: UInt32 = 113
    static let phaseField: UInt32 = 132

    func send(_ phase: ZoomPhase, magnification: Double) {
        Self.makeEvent(phase, magnification: magnification)?.post(tap: .cgSessionEventTap)
    }

    static func makeEvent(_ phase: ZoomPhase, magnification: Double) -> CGEvent? {
        guard let event = CGEvent(source: nil),
              let gestureEventType = CGEventType(rawValue: gestureEventType),
              let gestureKindField = CGEventField(rawValue: gestureKindField),
              let magnificationField = CGEventField(rawValue: magnificationField),
              let phaseField = CGEventField(rawValue: phaseField) else { return nil }
        event.type = gestureEventType
        event.setIntegerValueField(gestureKindField, value: magnificationKind)
        event.setIntegerValueField(phaseField, value: phase.rawValue)
        event.setDoubleValueField(magnificationField, value: magnification)
        // A held modifier key could otherwise change what the app does with the zoom.
        event.flags = []
        return event
    }
}
