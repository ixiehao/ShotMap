import Foundation

enum FrameVisualSimilarity {
    static func histogramDistance(_ lhs: [Float], _ rhs: [Float]) -> Float {
        guard lhs.count == rhs.count, !lhs.isEmpty else { return 1 }
        return zip(lhs, rhs).reduce(0) { $0 + abs($1.0 - $1.1) } / 2
    }

    static func hammingDistance(_ lhs: UInt64, _ rhs: UInt64) -> Int {
        (lhs ^ rhs).nonzeroBitCount
    }

    /// How different two frames look: colour distribution plus coarse
    /// structure. A global histogram alone calls a dark hallway a repeat of an
    /// unrelated dark title card, so the fingerprint carries the layout
    /// difference that separates two genuinely different shots.
    static func lookDistance(_ lhs: FrameDescriptor, _ rhs: FrameDescriptor) -> Float {
        let histogram = histogramDistance(lhs.histogram, rhs.histogram)
        let structure = Float(hammingDistance(lhs.fingerprint, rhs.fingerprint)) / 64
        return min(1, histogram * 1.8 + structure * 0.45)
    }
}
