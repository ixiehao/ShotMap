import Foundation

public enum PlaybackTime {
    public static func bounded(_ time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard time.isFinite, duration.isFinite, duration > 0 else { return 0 }
        return min(max(0, time), duration)
    }

    public static func timecode(_ time: TimeInterval) -> String {
        guard time.isFinite else { return "00:00:00.000" }
        let rounded = (max(0, time) * 1_000).rounded()
        let milliseconds = rounded >= Double(Int64.max) ? Int64.max : Int64(rounded)
        return String(format: "%02lld:%02lld:%02lld.%03lld",
                      milliseconds / 3_600_000, milliseconds / 60_000 % 60,
                      milliseconds / 1_000 % 60, milliseconds % 1_000)
    }
}
