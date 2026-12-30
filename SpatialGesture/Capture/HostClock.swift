import CoreMedia
import QuartzCore

/// The one clock of pointing, in seconds. Screen refreshes run on it too. Unlike the time of day, it is never corrected
/// while the Mac runs.
enum HostClock {
    static var now: TimeInterval { CACurrentMediaTime() }

    /// `cameraClock` is the one the camera's session stamps its pictures with. `nil` means that it has none of its own.
    static func seconds(ofPictureAt time: CMTime, on cameraClock: CMClock?) -> TimeInterval {
        guard let cameraClock else { return time.seconds }
        return CMSyncConvertTime(time, from: cameraClock, to: CMClockGetHostTimeClock()).seconds
    }
}
