import AVFoundation

@MainActor
public enum PlaybackSeek {
    /// The caller owns request cancellation and may cancel superseded AVPlayer seeks.
    /// A completion from an item that has since been replaced is never accepted.
    public static func to(_ player: AVPlayer, seconds: TimeInterval, tolerance: TimeInterval = 0) async -> Bool {
        guard let item = player.currentItem, !Task.isCancelled, seconds.isFinite, tolerance.isFinite else { return false }
        let target = CMTime(seconds: max(0, seconds), preferredTimescale: 60_000)
        let slack = CMTime(seconds: max(0, tolerance), preferredTimescale: 60_000)
        guard target.isNumeric, slack.isNumeric else { return false }
        let completed = await player.seek(to: target, toleranceBefore: slack, toleranceAfter: slack)
        return completed && !Task.isCancelled && player.currentItem === item
    }
}
