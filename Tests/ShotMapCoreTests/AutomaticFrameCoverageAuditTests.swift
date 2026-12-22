import XCTest
import CoreMedia
@testable import ShotMapApp

/// A short shot can occupy less than one time bucket. These tests pin the rule
/// that decides which decoded frames still need semantic evidence, so such a
/// shot is not dropped merely because a longer neighbour shares its bucket.
final class AutomaticFrameCoverageAuditTests: XCTestCase {
    private func record(
        id: Int, time: Double, histogram: [Float], fingerprint: UInt64,
        subjectDetail: Float = 0.8, text: Float = 0, verified: Bool = true
    ) -> AutomaticFrameRecord {
        var descriptor = FrameDescriptor(
            id: id, time: time, histogram: histogram, luminance: 0.45,
            blackRatio: 0, sharpness: 0.2, fingerprint: fingerprint, previewData: nil
        )
        descriptor.textOverlayScore = text
        descriptor.personObservationState = verified ? .observed : .notEvaluated
        descriptor.textObservationState = verified ? .observed : .notEvaluated
        descriptor.qualityEvidence = FrameQualityEvidence(
            rejection: nil, activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1),
            focusScore: 0.8, subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.3,
            informationFraction: 1, isSparseGraphic: false, subjectDetailScore: subjectDetail
        )
        var record = AutomaticFrameRecord(descriptor: descriptor,
            pts: CMTime(seconds: time, preferredTimescale: 60_000))
        record.independentTextScore = text
        return record
    }

    /// A dark room looks like an unrelated dark title to a colour histogram. The
    /// fingerprint separates them, so the room must still be inspected.
    func testADarkShotIsAuditedEvenWhenItsColourBucketIsAlreadyCovered() {
        var state = AutomaticFrameAnalysisState(
            policy: AutomaticFrameSamplingPolicy(duration: 36, targetCount: 9))
        let darkBucket = Array(repeating: Float(0.0625), count: 16)
        var brightBucket = Array(repeating: Float(0.01), count: 16)
        brightBucket[0] = 0.85
        state.records[1] = record(id: 1, time: 0.4, histogram: darkBucket, fingerprint: 0x3276_77F5_0606_070)
        // 29.6 s shares the 28-32 s bucket with the audited frame above.
        state.records[2] = record(id: 2, time: 29.6, histogram: darkBucket,
            fingerprint: 0xB030_30B0_F2BA_8282, verified: false)
        state.records[3] = record(id: 3, time: 30.4, histogram: brightBucket, fingerprint: 0x1111)

        let auditIDs = state.unrepresentedLookAuditIDs()
        XCTAssertTrue(auditIDs.contains(2),
            "A distinct shot inside an already covered time bucket still needs evidence")
        XCTAssertFalse(state.missingContentBuckets().contains(state.coverageBucket(for: 29.6)),
            "The fixture only reproduces the bucket collision, not a real coverage hole")
        XCTAssertTrue(state.coverageAuditIDs(limit: 4).contains(2),
            "Coverage audits must reach the distinct shot the buckets cannot describe")
    }

    func testAlreadyRepresentedLooksAreNotAuditedAgain() {
        var state = AutomaticFrameAnalysisState(
            policy: AutomaticFrameSamplingPolicy(duration: 36, targetCount: 9))
        let histogram = Array(repeating: Float(0.0625), count: 16)
        state.records[1] = record(id: 1, time: 4.0, histogram: histogram, fingerprint: 0x00FF_00FF_00FF_00FF)
        state.records[2] = record(id: 2, time: 4.6, histogram: histogram,
            fingerprint: 0x00FF_00FF_00FF_00FE, verified: false)

        XCTAssertFalse(state.unrepresentedLookAuditIDs().contains(2),
            "A neighbour of an audited frame is the same look and wastes the semantic budget")
    }

    func testOnlyTheStrongestFrameOfAnUnrepresentedLookIsProposed() {
        var state = AutomaticFrameAnalysisState(
            policy: AutomaticFrameSamplingPolicy(duration: 36, targetCount: 9))
        let represented = Array(repeating: Float(0.0625), count: 16)
        var distinct = Array(repeating: Float(0.01), count: 16)
        distinct[3] = 0.85
        state.records[1] = record(id: 1, time: 2.0, histogram: represented, fingerprint: 0x0)
        state.records[2] = record(id: 2, time: 20.0, histogram: distinct,
            fingerprint: 0xFFFF_0000_FFFF_0000, subjectDetail: 0.2, verified: false)
        state.records[3] = record(id: 3, time: 20.5, histogram: distinct,
            fingerprint: 0xFFFF_0000_FFFF_0000, subjectDetail: 1.0, verified: false)

        XCTAssertEqual(state.unrepresentedLookAuditIDs(), [3],
            "One representative per look, chosen by readable detail")
    }

    func testConfirmedCardRunIsNeverProposedForSemanticAudit() throws {
        var state = AutomaticFrameAnalysisState(
            policy: AutomaticFrameSamplingPolicy(duration: 100, targetCount: 9))
        for id in 0..<9 {
            state.records[id] = record(id: id, time: 5 + Double(id) * 8,
                histogram: Array(repeating: Float(0.0625), count: 16),
                fingerprint: UInt64(id + 1) << 40, subjectDetail: 0.8)
            state.records[id]?.descriptor.faceScore = 0.5
        }
        state.records[10] = record(id: 10, time: 80,
            histogram: Array(repeating: Float(0.02), count: 16), fingerprint: 0xAA00, text: 0.9)
        state.records[11] = record(id: 11, time: 90,
            histogram: Array(repeating: Float(0.02), count: 16), fingerprint: 0xBB00, text: 0.9)
        try state.confirmTerminalCardRun()

        XCTAssertTrue(state.isConfirmedCardTime(85))
        XCTAssertFalse(state.unrepresentedLookAuditIDs().contains(10),
            "Confirmed credits are not content, whatever their colour bucket says")
        XCTAssertFalse(state.unrepresentedLookAuditIDs().contains(11))
    }
}
