import CoreGraphics
import Foundation
import Synchronization

/// Clicks when the thumb taps the index knuckle (K3 to K7). Asks whether it may, takes the cursor back to where the
/// finger pointed before the tap, asks again, and clicks.
final class TapClicker: Sendable {
    private struct State {
        var recognizer: KnuckleTapRecognizer
        var latestClickTime = -TimeInterval.infinity
        var hasLatestClickFailed = false
        var areCodingAppsAllowed = false
    }

    private let config: KnuckleTapConfig
    private let cursor: any CursorHolding
    private let windows: any WindowFinding
    private let clicks: any Clicking
    private let now: @Sendable () -> TimeInterval
    private let state: Mutex<State>

    /// Tests keep their own time.
    init(
        config: KnuckleTapConfig,
        cursor: any CursorHolding,
        windows: any WindowFinding,
        clicks: any Clicking,
        now: @escaping @Sendable () -> TimeInterval = { HostClock.now }
    ) {
        self.config = config
        self.cursor = cursor
        self.windows = windows
        self.clicks = clicks
        self.now = now
        state = Mutex(State(recognizer: KnuckleTapRecognizer(config: config)))
    }

    /// Whether macOS could not make the latest click.
    var hasLatestClickFailed: Bool { state.withLock { $0.hasLatestClickFailed } }

    /// Whether windows of coding apps may be clicked.
    func setCodingAppsAllowed(_ areAllowed: Bool) {
        state.withLock { $0.areCodingAppsAllowed = areAllowed }
    }

    /// `activeGesture` is what the engine decided for this picture. Returns after the button is up again. The next
    /// picture must wait for that, so that nothing moves the cursor while the button is down (K4).
    func watch(_ picture: CameraPicture, activeGesture: ContinuousGesture?) async {
        let clickPictureTime = state.withLock {
            $0.recognizer.clickPictureTime(after: picture, activeGesture: activeGesture)
        }
        guard let clickPictureTime else { return }
        await click(atPlaceOfPicture: clickPictureTime, tapEndTime: picture.hostTime)
    }

    private func click(atPlaceOfPicture hostTime: TimeInterval, tapEndTime: TimeInterval) async {
        guard now() - state.withLock({ $0.latestClickTime }) >= config.secondsBetweenClicks,
              let place = cursor.clickPlace(atHostTime: hostTime), await isWindowAllowed(at: place, since: tapEndTime),
              cursor.hold(atHostTime: hostTime) else { return }
        defer { cursor.letGo() }
        // Another window can have come up since, or somebody used the trackpad.
        guard await isWindowAllowed(at: place, since: tapEndTime), cursor.isStillHeld else { return }
        let pressTime = now()
        do {
            try await clicks.click(at: place)
            state.withLock {
                $0.latestClickTime = pressTime
                $0.hasLatestClickFailed = false
            }
        } catch {
            state.withLock { $0.hasLatestClickFailed = true }
        }
    }

    /// False too if macOS took too long to answer.
    private func isWindowAllowed(at place: CGPoint, since tapEndTime: TimeInterval) async -> Bool {
        let owner = await windows.owner(ofWindowAt: place)
        guard now() - tapEndTime <= config.longestSecondsUntilClick else { return false }
        return switch owner {
        case .codingApp: state.withLock { $0.areCodingAppsAllowed }
        case .otherApp: true
        case nil: false
        }
    }
}
