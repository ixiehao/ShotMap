import AVFoundation
import Foundation
import XCTest
@testable import ShotMapApp

final class FrameSelectionOptimizationTests: XCTestCase {
    func testStaticLayoutsFillWithSeparatedTimesInsteadOfTheSharpestAdjacentCopies() {
        let frames = (0..<48).map { index in
            FrameDescriptor(id: index, time: Double(index),
                histogram: Array(repeating: 1 / 16, count: 16), luminance: 0.5,
                blackRatio: 0, sharpness: 0.1 + Float(index) * 0.001,
                fingerprint: 0, previewData: nil)
        }
        let selected = FrameSelection.chooseFrames(from: frames, count: 9).sorted { $0.time < $1.time }
        XCTAssertEqual(selected.count, 9)
        XCTAssertEqual(Set(selected.map(\.id)).count, 9)
        XCTAssertLessThanOrEqual(selected.first?.time ?? 48, 1)
        XCTAssertEqual(selected.last?.time, 47)
        let gaps = zip(selected.dropFirst(), selected).map { $0.time - $1.time }
        XCTAssertGreaterThanOrEqual(gaps.min() ?? 0, 3,
                                   "Static content needs temporal coverage after visual alternatives are exhausted")
    }

    func testObservedCoverageReplacesWeakCrowdedSamplesBelowBestCloseupThreshold() {
        let times: [Double] = [0, 70, 140, 210, 300, 301.5, 303, 490, 560, 630, 350, 410]
        var frames = makeFrames(seed: 987, count: times.count)
        frames = frames.enumerated().map { index, original in
            var frame = FrameDescriptor(id: original.id, time: times[index], histogram: original.histogram,
                luminance: index == 5 ? 0.18 : 0.5, blackRatio: 0, sharpness: 0.18,
                fingerprint: original.fingerprint, previewData: nil)
            let focus: Float = index == 4 ? 0.30 : (index == 5 ? 0.60 : (index == 10 ? 0.70 : 0.80))
            frame.qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: focus,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.3, informationFraction: 1, isSparseGraphic: false)
            if index == 6 { frame.faceScore = 1; frame.bodyScore = 1 }
            return frame
        }
        let selected = Array(frames.prefix(10))
        let highestQuality = frames.map(\.qualityScore).max()!
        XCTAssertLessThan(frames[10].qualityScore, highestQuality * 0.70)
        XCTAssertLessThan(frames[11].qualityScore, highestQuality * 0.70)
        let repaired = FrameSelection.improveTimelineCoverage(selected, candidates: frames, count: 10)
        XCTAssertEqual(repaired.count, selected.count)
        XCTAssertFalse(repaired.contains { $0.id == 4 }, "The weak pan must not retain a slot beside two better local moments")
        XCTAssertFalse(repaired.contains { $0.id == 5 })
        XCTAssertTrue(repaired.contains { $0.id == 6 }, "Keep the readable principal subject")
        XCTAssertTrue(repaired.contains { $0.id == 10 })
        XCTAssertTrue(repaired.contains { $0.id == 11 })

        for state: FrameEvidenceState? in [nil, .notEvaluated, .failed] {
            let legacy = frames.map { original -> FrameDescriptor in
                var frame = original
                if let state { frame.qualityEvidence?.state = state }
                else { frame.qualityEvidence = nil }
                return frame
            }
            let unchanged = FrameSelection.improveTimelineCoverage(Array(legacy.prefix(10)), candidates: legacy, count: 10)
            XCTAssertEqual(unchanged.map(\.id), Array(legacy.prefix(10)).map(\.id),
                "Relative detail improvements require actually observed evidence")
        }
    }

    func testObservedRelativeCoverageDoesNotTradeDetailForExposure() {
        var frames = makeFrames(seed: 654, count: 4)
        let times: [Double] = [0, 1, 100, 50]
        frames = frames.enumerated().map { index, original in
            var frame = FrameDescriptor(id: original.id, time: times[index], histogram: original.histogram,
                luminance: index == 0 ? 0.08 : 0.5, blackRatio: 0, sharpness: 0.18,
                fingerprint: original.fingerprint, previewData: nil)
            let focus: Float = index == 3 ? 0.4 : 0.8
            frame.qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: focus,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.3, informationFraction: 1, isSparseGraphic: false)
            if index == 1 { frame.faceScore = 1; frame.bodyScore = 1 }
            return frame
        }
        XCTAssertGreaterThan(frames[3].qualityScore, frames[0].qualityScore)
        let selected = Array(frames.prefix(3))
        XCTAssertEqual(FrameSelection.improveTimelineCoverage(selected, candidates: frames, count: 3).map(\.id), selected.map(\.id))
    }

    func testAuditedNearIdenticalMomentsUseADistinctAvailableAlternative() {
        var frames = makeFrames(seed: 120, count: 10)
        let histogramA: [Float] = [0.4, 0.3, 0.3]
        let histogramB: [Float] = [0.15, 0.3, 0.55]
        frames[0] = FrameDescriptor(id: 0, time: 11.45, histogram: histogramA, luminance: 0.5,
            blackRatio: 0, sharpness: 0.2, fingerprint: 0x3E3E_3E3E_3E3E_3E3E, previewData: nil)
        frames[1] = FrameDescriptor(id: 1, time: 12.37, histogram: histogramB, luminance: 0.5,
            blackRatio: 0, sharpness: 0.2, fingerprint: 0x3E3E_3E3E_3E3E_3E3E ^ 0x1FF, previewData: nil)
        for index in 2..<frames.count {
            let original = frames[index]
            frames[index] = FrameDescriptor(id: original.id, time: 30 + Double(index) * 10,
                histogram: original.histogram, luminance: original.luminance, blackRatio: original.blackRatio,
                sharpness: original.sharpness, fingerprint: original.fingerprint, previewData: nil)
        }
        for index in frames.indices {
            frames[index].qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: index == 1 ? 0.55 : 0.65,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.3, informationFraction: 1, isSparseGraphic: false)
        }
        let selected = Array(frames.prefix(9))
        let repaired = FrameSelection.improveVisualDiversity(selected, pool: frames, count: 9)
        XCTAssertEqual(repaired.count, 9)
        XCTAssertEqual(Set(repaired.map(\.id)).count, 9)
        XCTAssertTrue(repaired.contains { $0.id == 0 })
        XCTAssertFalse(repaired.contains { $0.id == 1 })
        XCTAssertTrue(repaired.contains { $0.id == 9 })
    }

    func testSupplementalDuplicateReviewRequiresADistinctAlternative() {
        let fingerprints: [UInt64] = [0, 0x00FF_FFFF, 0xFFFF_0000_FFFF_0000, .max]
        let frames = fingerprints.enumerated().map { index, fingerprint in
            var frame = FrameDescriptor(id: index, time: Double(index * 5), histogram: [0.4, 0.6],
                luminance: 0.5, blackRatio: 0, sharpness: 0.2, fingerprint: fingerprint, previewData: nil)
            frame.qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: index == 1 ? 0.60 : 0.65,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.2, informationFraction: 1, isSparseGraphic: false)
            return frame
        }
        let selected = Array(frames.prefix(2))
        func confirmsDuplicate(_ lhs: FrameDescriptor, _ rhs: FrameDescriptor) -> Bool {
            let pair = Set([lhs.id, rhs.id])
            return pair == [0, 1] || pair == [0, 2]
        }
        XCTAssertEqual(FrameSelection.improveVisualDiversity(selected, pool: frames, count: 2).map(\.id), [0, 1])
        let unavailable = FrameSelection.improveVisualDiversity(selected, pool: frames, count: 2,
            reviewDuplicate: { _, _ in false })
        XCTAssertEqual(unavailable.map(\.id), [0, 1])
        let noDistinctAlternative = FrameSelection.improveVisualDiversity(selected, pool: Array(frames.prefix(3)),
            count: 2, reviewDuplicate: confirmsDuplicate)
        XCTAssertEqual(noDistinctAlternative.map(\.id), [0, 1])
        var replacements: [[Int]] = []
        let reviewed = FrameSelection.improveVisualDiversity(selected, pool: frames,
            count: 2, reviewDuplicate: confirmsDuplicate) { removed, retained, replacement in
                replacements.append([removed.id, retained.id, replacement.id])
            }
        XCTAssertEqual(reviewed.map(\.id), [0, 3])
        XCTAssertEqual(replacements, [[1, 0, 3]])
    }

    func testMixedExposureFallbackKeepsEnoughUsableFramesForFullGrid() throws {
        func auditedFrame(_ index: Int, bright: Bool) throws -> FrameDescriptor {
            let canvas = try XCTUnwrap(CGContext(data: nil, width: 320, height: 180, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            canvas.setFillColor(gray: bright ? 0.48 : 0.02, alpha: 1)
            canvas.fill(CGRect(x: 0, y: 0, width: 320, height: 180))
            canvas.setFillColor(gray: bright ? 0.76 : 0.45, alpha: 1)
            let position = index % 9
            canvas.fill(CGRect(x: 18 + position * 22, y: 50 + position * 3, width: 76, height: 60))
            canvas.fill(CGRect(x: 24 + position * 22, y: 39 + position * 3, width: 9, height: 83))
            let image = try XCTUnwrap(canvas.makeImage())
            let metrics = PixelMetrics.make(from: image)
            var frame = FrameDescriptor(id: index, time: Double(index) * 1.5, histogram: metrics.histogram,
                luminance: metrics.luminance, blackRatio: metrics.blackRatio, brightRatio: metrics.brightRatio,
                dominantToneRatio: metrics.dominantToneRatio, sharpness: metrics.sharpness,
                fingerprint: metrics.fingerprint, previewData: nil)
            frame.qualityEvidence = FrameQualityAnalyzer.assess(image: image)
            return frame
        }

        let mixed = try (0..<9).map { try auditedFrame($0, bright: $0 == 0) }
        XCTAssertTrue(mixed.allSatisfy(\.isUsable))
        XCTAssertGreaterThan(mixed[0].qualityScore, 0)
        XCTAssertTrue(mixed.dropFirst().allSatisfy { $0.qualityScore == 0 })
        XCTAssertEqual(FrameSelection.chooseFrames(from: mixed, count: 9).map(\.id), Array(0..<9))

        let extraBright = try (9..<17).map { try auditedFrame($0, bright: true) }
        let full = FrameSelection.chooseFrames(from: mixed + extraBright, count: 9)
        XCTAssertEqual(full.count, 9)
        XCTAssertTrue(full.allSatisfy { $0.qualityScore > 0 })
    }

    func testStaticAuditedVideoKeepsUniqueTimestampsWhenNoDistinctAlternativeExists() {
        let frames = (0..<12).map { index -> FrameDescriptor in
            var frame = FrameDescriptor(id: index, time: Double(index), histogram: [0.4, 0.6], luminance: 0.5,
                blackRatio: 0, sharpness: 0.2, fingerprint: 0x00FF_00FF_00FF_00FF, previewData: nil)
            frame.qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: 0.6,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.2, informationFraction: 1, isSparseGraphic: false)
            return frame
        }
        let selected = FrameSelection.chooseFrames(from: frames, count: 9)
        XCTAssertEqual(selected.count, 9)
        XCTAssertEqual(Set(selected.map(\.time)).count, 9)
    }

    func testExactRequestsDoNotMergeDistinctVFRMomentsInOneNominalFrameBucket() {
        // These can be distinct source frames in a VFR clip even though a
        // nominal 30fps index would round both timestamps to frame 30.
        let requests = FrameImageRequestBatch(planTimes: [(index: 0, times: [1.001]), (index: 1, times: [1.009])])
        XCTAssertEqual(requests.requestedTimes.count, 2)
        XCTAssertEqual(requests.planIndices(for: requests.requestedTimes[0]), [0])
        XCTAssertEqual(requests.planIndices(for: requests.requestedTimes[1]), [1])
    }

    func testRoundedDecoderRequestStillMapsBackToItsPlan() throws {
        // 29.97fps half-frame boundary: conversion to the decoder timebase
        // rounds up, whereas a key made from the original Double rounds down.
        let seconds = 47.5 * 1_001 / 30_000 - 0.000_001
        let requests = FrameImageRequestBatch(planTimes: [(index: 7, times: [seconds])])
        let submitted = try XCTUnwrap(requests.requestedTimes.first)
        XCTAssertEqual(requests.planIndices(for: submitted), [7])
        XCTAssertEqual(requests.planIndices(for: CMTime(value: submitted.value * 2, timescale: submitted.timescale * 2)), [7])
    }

    func testSharedExactRequestsDecodeOnceWithoutDuplicatingAPlan() throws {
        let requests = FrameImageRequestBatch(planTimes: [
            (index: 4, times: [2, 1, 1.000_000_1]),
            (index: 9, times: [1])
        ])
        XCTAssertEqual(requests.requestedTimes.map(\.seconds), [1, 2])
        XCTAssertEqual(requests.planIndices(for: CMTime(seconds: 1, preferredTimescale: 600)), [4, 9])
        XCTAssertEqual(requests.planIndices(for: CMTime(seconds: 2, preferredTimescale: 600)), [4])
        XCTAssertTrue(requests.planIndices(for: .invalid).isEmpty)
    }

    func testIncrementalDiversityMatchesFullRecalculation() {
        for seed in 0..<16 {
            let frames = makeFrames(seed: UInt64(seed), count: 24)
            let scenes = Dictionary(uniqueKeysWithValues: frames.map { ($0.id, $0.id / 7) })
            for count in [0, 1, 9, 16, 30] {
                XCTAssertEqual(
                    FrameSelection.selectStoryDiverse(from: frames, sceneIndexByID: scenes, count: count).map(\.id),
                    referenceSelection(frames, scenes: scenes, count: count).map(\.id),
                    "seed=\(seed), count=\(count)"
                )
            }
        }
    }

    func testASecondSlotNeverDisplacesASceneThatIsStillMissing() {
        func frame(_ id: Int, time: Double, sharpness: Float, histogram: Float, fingerprint: UInt64) -> FrameDescriptor {
            var values = Array(repeating: (1 - histogram) / 15, count: 16)
            values[3] = histogram
            return FrameDescriptor(id: id, time: time, histogram: values, luminance: 0.45,
                blackRatio: 0, sharpness: sharpness, fingerprint: fingerprint, previewData: nil)
        }
        // Two excellent frames of one shot, one weak frame of another shot.
        let bright = frame(1, time: 3.0, sharpness: 0.5, histogram: 0.9, fingerprint: 0x00FF_00FF_00FF_00FF)
        let brightNeighbour = frame(2, time: 4.4, sharpness: 0.5, histogram: 0.85, fingerprint: 0x00FF_00FF_00FF_00FE)
        let weak = frame(3, time: 20, sharpness: 0.02, histogram: 0.1, fingerprint: 0xFF00_FF00_FF00_FF00)
        let scenes = [1: 0, 2: 0, 3: 1]

        let selected = FrameSelection.selectStoryDiverse(
            from: [bright, brightNeighbour, weak], sceneIndexByID: scenes, count: 2
        )
        XCTAssertTrue(selected.contains { $0.id == 3 },
            "A sharper crop of a chosen shot must not cost a scene that is still missing")
    }

    func testFullSizeDiversityMatchesFullRecalculation() {
        let frames = makeFrames(seed: 42)
        let scenes = Dictionary(uniqueKeysWithValues: frames.map { ($0.id, $0.id / 7) })
        XCTAssertEqual(
            FrameSelection.selectStoryDiverse(from: frames, sceneIndexByID: scenes, count: 64).map(\.id),
            referenceSelection(frames, scenes: scenes, count: 64).map(\.id)
        )
    }

    func testDiversityPreservesTiesAndDuplicateRemoval() {
        let original = makeFrames(seed: 4)[0]
        let duplicate = FrameDescriptor(
            id: 1000, time: original.time + 10, histogram: original.histogram,
            luminance: original.luminance, blackRatio: original.blackRatio,
            sharpness: original.sharpness, fingerprint: original.fingerprint, previewData: nil
        )
        let frames = [original, duplicate] + makeFrames(seed: 9, count: 24)
        XCTAssertEqual(
            FrameSelection.selectStoryDiverse(from: frames, sceneIndexByID: [:], count: 64).map(\.id),
            referenceSelection(frames, scenes: [:], count: 64).map(\.id)
        )
    }

    func testZeroOrNegativeEvenSpacingReturnsNoFrames() {
        let frames = makeFrames(seed: 1)
        XCTAssertTrue(FrameSelection.evenlySpaced(frames, count: 0).isEmpty)
        XCTAssertTrue(FrameSelection.evenlySpaced(frames, count: -1).isEmpty)
    }

    func testCancelledManualCaptureDoesNotOpenTheAsset() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await ManualFrameExtractor.captureFrame(
                from: URL(fileURLWithPath: "/nonexistent/shotmap-cancelled-input.mov"),
                at: 1, identifier: 1
            )
        }
        do {
            _ = try await task.value
            XCTFail("A cancelled capture must not return a frame")
        } catch is CancellationError {
            // Cancellation takes precedence over missing-file/codec errors.
        } catch {
            XCTFail("Expected cancellation, received \(error)")
        }
    }

    func testPresentationUpgradeRetainsEveryUnrefinedFrameInOrder() {
        let frames = (0..<9).map { CapturedFrame(id: $0, time: Double($0), jpegData: Data([$0 == 0 ? 0 : 1])) }
        XCTAssertEqual(
            VideoStoryboardAnalyzer.presentationUpgradeInputs(frames, refinedIDs: [1, 4, 8]).map(\.id),
            [0, 2, 3, 5, 6, 7]
        )
        XCTAssertEqual(VideoStoryboardAnalyzer.presentationUpgradeInputs(frames, refinedIDs: []).map(\.id), frames.map(\.id))
        XCTAssertTrue(VideoStoryboardAnalyzer.presentationUpgradeInputs(frames, refinedIDs: Set(frames.map(\.id))).isEmpty)
    }

    /// Run explicitly in release mode; timing is diagnostic, never a flaky CI
    /// assertion. This measures selection only, not video decode or export.
    func testSelectionMicrobenchmarkWhenRequested() {
        guard ProcessInfo.processInfo.environment["SHOTMAP_RUN_SELECTION_BENCHMARK"] == "1" else { return }
        let frames = makeFrames(seed: 42)
        let scenes = Dictionary(uniqueKeysWithValues: frames.map { ($0.id, $0.id / 7) })
        let rounds = 50
        let oldStart = Date()
        var oldIDs: [Int] = []
        for _ in 0..<rounds { oldIDs = referenceSelection(frames, scenes: scenes, count: 64).map(\.id) }
        let oldDuration = Date().timeIntervalSince(oldStart)
        let newStart = Date()
        var newIDs: [Int] = []
        for _ in 0..<rounds {
            newIDs = FrameSelection.selectStoryDiverse(from: frames, sceneIndexByID: scenes, count: 64).map(\.id)
        }
        let newDuration = Date().timeIntervalSince(newStart)
        XCTAssertEqual(oldIDs, newIDs)
        print("SELECTION_BENCHMARK candidates=144 target=64 rounds=\(rounds) reference_s=\(oldDuration) incremental_s=\(newDuration)")
    }

    func testLongVideoRecoversAFalseDuplicateFromTheVerifiedPool() {
        func frame(_ id: Int, _ time: Double, _ fingerprint: UInt64,
                   histogram: [Float] = [0.5, 0.5], focus: Float = 0.7) -> FrameDescriptor {
            var result = FrameDescriptor(id: id, time: time, histogram: histogram, luminance: 0.5,
                blackRatio: 0, sharpness: 0.16, fingerprint: fingerprint, previewData: nil)
            result.qualityEvidence = FrameQualityEvidence(rejection: nil,
                activeContentRect: CGRect(x: 0, y: 0, width: 1, height: 1), focusScore: focus,
                subjectFocusScore: nil, contrast: 0.2, edgeCoverage: 0.3, informationFraction: 1, isSparseGraphic: false)
            return result
        }
        let first = frame(0, 0, 0)
        let selection = [
            first, frame(1, 100, momentFingerprints[1], focus: 0.55),
            frame(2, 102, momentFingerprints[2]), frame(3, 290, momentFingerprints[3]),
            frame(4, 560, momentFingerprints[4])
        ]
        let missed = frame(5, 450, 0b111, histogram: [0.2, 0.8], focus: 0.8)
        let duplicate = frame(6, 700, 0, focus: 0.95)
        let onlyExposureChanged = frame(7, 730, 0, histogram: [0.2, 0.8], focus: 0.95)
        let nearby = frame(8, 105, 0b111, histogram: [0.2, 0.8], focus: 0.9)
        var blurred = frame(9, 610, 0b111, histogram: [0.2, 0.8], focus: 0.9)
        blurred.qualityEvidence?.rejection = .severelyBlurred
        let alternatives = [duplicate, onlyExposureChanged, nearby, blurred]
        let pool = alternatives + [missed]

        let result = FrameSelection.longVideoCoverageReplacement(in: selection, from: pool, duration: 900)
        XCTAssertEqual(result?.index, 1)
        XCTAssertEqual(result?.frame.id, missed.id)
        XCTAssertNil(FrameSelection.longVideoCoverageReplacement(in: selection, from: alternatives, duration: 900))
        XCTAssertNil(FrameSelection.longVideoCoverageReplacement(in: selection, from: pool, duration: 599))
        let spaced = [first, frame(10, 175, momentFingerprints[5])] + Array(selection.dropFirst(3))
        XCTAssertNil(FrameSelection.longVideoCoverageReplacement(in: spaced, from: pool, duration: 900))
    }

    // MARK: - Repeated moment spreading

    /// Sharpness that yields the requested legacy quality score at full exposure
    /// (luminance 0.5): quality = 0.35 + min(1, sharpness / 0.18) * 0.55.
    private func sharpness(forQuality quality: Float) -> Float {
        (quality - 0.35) / 0.55 * 0.18
    }

    /// Pairwise Hamming distance stays at or above 32 for every pair here, so
    /// these frames differ visually even when their colour histograms match.
    private let momentFingerprints: [UInt64] = [
        0x0000_0000_0000_0000, 0x0F0F_0F0F_0F0F_0F0F, 0x00FF_00FF_00FF_00FF,
        0x5555_5555_5555_5555, 0xAAAA_AAAA_AAAA_AAAA, 0xCCCC_CCCC_CCCC_CCCC,
        0xF0F0_F0F0_F0F0_F0F0, 0x3333_3333_3333_3333, 0x0000_FFFF_0000_FFFF,
        0xFFFF_0000_FFFF_0000, 0x0000_0000_FFFF_FFFF, 0xFFFF_0000_0000_FFFF,
    ]

    private func momentFrame(
        id: Int, time: Double, quality: Float, fingerprintIndex: Int,
        histogram: [Float] = [0.5, 0.5, 0, 0], faceScore: Float = 0
    ) -> FrameDescriptor {
        var frame = FrameDescriptor(id: id, time: time, histogram: histogram, luminance: 0.5,
            blackRatio: 0, sharpness: sharpness(forQuality: quality),
            fingerprint: momentFingerprints[fingerprintIndex], previewData: nil)
        frame.faceScore = faceScore
        return frame
    }

    /// Nine slots over a 90 s clip: six well spread frames plus a triple that
    /// landed inside 0.8 s. The extra pool frames probe each bar: a weak remote
    /// frame (below floor), a strong but nearby frame (below distance), and a
    /// strong remote frame that should win the slot.
    func testRepeatedMomentSpendsItsSlotOnADistantQualifiedFrame() {
        let times: [Double] = [0, 15, 30, 40.0, 40.4, 40.8, 60, 75, 90]
        let qualities: [Float] = [0.75, 0.75, 0.75, 0.85, 0.88, 0.90, 0.75, 0.75, 0.75]
        let selection = times.enumerated().map { index, time in
            momentFrame(id: index, time: time, quality: qualities[index], fingerprintIndex: index)
        }
        let weakRemote = momentFrame(id: 100, time: 82, quality: 0.40, fingerprintIndex: 9)
        let strongNearby = momentFrame(id: 101, time: 45, quality: 0.70, fingerprintIndex: 10)
        let strongRemote = momentFrame(id: 102, time: 50, quality: 0.80, fingerprintIndex: 11)

        let result = FrameSelection.spreadingRepeatedMoments(
            selection, pool: selection + [weakRemote, strongNearby, strongRemote], count: 9)

        XCTAssertEqual(result.count, 9)
        XCTAssertEqual(Set(result.map(\.id)).count, 9)
        XCTAssertEqual(result.map(\.time), result.map(\.time).sorted())
        XCTAssertEqual(result.map(\.time), [0, 15, 30, 40.4, 40.8, 50, 60, 75, 90],
            "The weakest member of the crowded triple gives way to a remote frame that clears both bars")
        XCTAssertTrue(result.contains { $0.id == 102 })
    }

    func testRepeatedMomentKeepsCrowdedSlotWithoutAQualifiedDistantFrame() {
        let times: [Double] = [0, 15, 30, 40.0, 40.4, 40.8, 60, 75, 90]
        let qualities: [Float] = [0.75, 0.75, 0.75, 0.85, 0.88, 0.90, 0.75, 0.75, 0.75]
        let selection = times.enumerated().map { index, time in
            momentFrame(id: index, time: time, quality: qualities[index], fingerprintIndex: index)
        }
        // A nearby frame fails the distance bar even at high quality, and a
        // remote frame below the quality floor must not take the slot either.
        let strongNearby = momentFrame(id: 101, time: 45, quality: 0.85, fingerprintIndex: 10)
        let weakRemote = momentFrame(id: 102, time: 82, quality: 0.40, fingerprintIndex: 11)

        let result = FrameSelection.spreadingRepeatedMoments(
            selection, pool: selection + [strongNearby, weakRemote], count: 9)

        XCTAssertEqual(result.map(\.id), selection.map(\.id),
            "A repeated moment is kept rather than traded for a nearby or weak frame")
    }

    func testRepeatedMomentRepairsOnlyOneCrowdedPairOnASmallSheet() {
        let times: [Double] = [0, 15, 30, 40.0, 40.4, 55, 70.0, 70.4, 90]
        let qualities: [Float] = [0.75, 0.75, 0.75, 0.85, 0.88, 0.75, 0.88, 0.90, 0.75]
        let selection = times.enumerated().map { index, time in
            momentFrame(id: index, time: time, quality: qualities[index], fingerprintIndex: index)
        }
        let remote = momentFrame(id: 100, time: 47, quality: 0.80, fingerprintIndex: 9)
        let remoteToo = momentFrame(id: 101, time: 82, quality: 0.80, fingerprintIndex: 10)

        let result = FrameSelection.spreadingRepeatedMoments(
            selection, pool: selection + [remote, remoteToo], count: 9)

        XCTAssertEqual(result.count, 9)
        XCTAssertEqual(result.map(\.time), [0, 15, 30, 40.4, 55, 70.0, 70.4, 82, 90],
            "A nine-slot sheet spends one repair on its weakest repeated moment and stops")
        XCTAssertTrue(result.contains { $0.id == 6 } && result.contains { $0.id == 7 },
            "The second crowded pair stays intact once the repair budget is spent")
    }

    func testRepeatedMomentRequiresMoreThanThreeSlotsAndAnAlternative() {
        let small = [10.0, 10.4, 90].enumerated().map { index, time in
            momentFrame(id: index, time: time, quality: 0.85, fingerprintIndex: index)
        }
        let remote = momentFrame(id: 9, time: 50, quality: 0.85, fingerprintIndex: 9)
        XCTAssertEqual(FrameSelection.spreadingRepeatedMoments(small, pool: small + [remote], count: 3).map(\.id),
            small.map(\.id), "A three-slot sheet has no redundant slot to spend")

        let spread = [0.0, 15, 30, 45, 60, 75, 90].enumerated().map { index, time in
            momentFrame(id: index, time: time, quality: 0.80, fingerprintIndex: index)
        }
        XCTAssertEqual(FrameSelection.spreadingRepeatedMoments(spread, pool: spread, count: 7).map(\.id),
            spread.map(\.id), "An evenly spread sheet is returned unchanged")
    }

    /// End to end through `chooseFrames`: the pool maximum is an outlier face
    /// frame, so the anchor-replacement bar (70% of the pool ceiling) blocks the
    /// coverage pass, leaving two repeated pairs on the sheet. Only the exported
    /// sheet repairs one of them; provisional rankings opt out.
    func testSpreadCrowdedMomentsFlagOnlyRepairsTheExportedSheet() {
        let histogramA: [Float] = [0.5, 0.5, 0, 0]
        let histogramB: [Float] = [0, 0, 0.5, 0.5]
        let frames: [FrameDescriptor] = [
            momentFrame(id: 1, time: 10, quality: 1.88, fingerprintIndex: 0, histogram: histogramA, faceScore: 1),
            momentFrame(id: 2, time: 20, quality: 0.888, fingerprintIndex: 1, histogram: histogramA),
            momentFrame(id: 3, time: 20.4, quality: 0.90, fingerprintIndex: 2, histogram: histogramA),
            momentFrame(id: 4, time: 35, quality: 0.869, fingerprintIndex: 3, histogram: histogramA),
            momentFrame(id: 5, time: 45, quality: 0.88, fingerprintIndex: 4, histogram: histogramB),
            momentFrame(id: 6, time: 45.4, quality: 0.90, fingerprintIndex: 5, histogram: histogramB),
            momentFrame(id: 7, time: 60, quality: 0.869, fingerprintIndex: 6, histogram: histogramB),
        ]

        let provisional = FrameSelection.chooseFrames(from: frames, count: 5, spreadCrowdedMoments: false)
        XCTAssertEqual(provisional.map(\.time), [10, 20, 20.4, 45, 45.4],
            "A provisional ranking keeps the repeated pairs the coverage guards could not repair")
        let sharedSelection = FrameSelection.chooseFrames(from: frames, count: 5)
        XCTAssertEqual(sharedSelection.map(\.id), provisional.map(\.id),
            "Callers such as manual suggestions must opt in to use the final-sheet repair")

        let exported = FrameSelection.chooseFrames(from: frames, count: 5, spreadCrowdedMoments: true)
        XCTAssertEqual(exported.count, 5)
        XCTAssertEqual(exported.map(\.time), exported.map(\.time).sorted())
        XCTAssertEqual(exported.map(\.time), [10, 20, 20.4, 35, 45.4],
            "The exported sheet trades the weaker repeated pair member for an uncovered stretch")
        XCTAssertEqual(Set(exported.map(\.id)), Set([1, 2, 3, 4, 6]))
    }

    private func makeFrames(seed: UInt64, count: Int = 144) -> [FrameDescriptor] {
        var state = seed &+ 1
        func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state
        }
        return (0..<count).map { index in
            let bins = (0..<16).map { _ in Float(next() % 100 + 1) }
            let total = bins.reduce(0, +)
            return FrameDescriptor(
                id: index, time: Double(index) * 1.3,
                histogram: bins.map { $0 / total }, luminance: 0.45,
                blackRatio: 0.02, sharpness: Float(next() % 100) / 500 + 0.1,
                fingerprint: next(), previewData: nil
            )
        }
    }

    // Deliberately simple full-recalculation oracle for just the diversity
    // kernel. Scene detection, pool filtering and coverage are not duplicated.
    private func referenceSelection(_ frames: [FrameDescriptor], scenes: [Int: Int], count: Int) -> [FrameDescriptor] {
        let maxQuality = max(0.001, frames.map(\.qualityScore).max() ?? 0.001)
        var remaining = frames
        var selected: [FrameDescriptor] = []
        var sceneUses: [Int: Int] = [:]
        func utility(_ frame: FrameDescriptor) -> Float {
            let quality = frame.qualityScore / maxQuality
            guard !selected.isEmpty else { return quality }
            let novelty = selected.map {
                min(1, FrameVisualSimilarity.histogramDistance(frame.histogram, $0.histogram) * 1.8
                    + Float(FrameVisualSimilarity.hammingDistance(frame.fingerprint, $0.fingerprint)) / 64 * 0.45)
            }.min() ?? 1
            let uses = scenes[frame.id].map { sceneUses[$0, default: 0] } ?? 0
            let penalty: Float = uses == 0 ? 0 : (uses == 1 ? 0.24 : 0.40)
            let contentConfidence = min(1, max(0, frame.qualityScore) / 0.15)
            return quality * 0.72 + novelty * 0.48 * contentConfidence - penalty
        }
        while selected.count < count {
            let unrepresented = remaining.filter { frame in
                guard let scene = scenes[frame.id] else { return true }
                return sceneUses[scene, default: 0] == 0
            }
            let eligible = unrepresented.isEmpty ? remaining : unrepresented
            guard let winner = eligible.max(by: { utility($0) < utility($1) }) else { break }
            selected.append(winner)
            if let scene = scenes[winner.id] { sceneUses[scene, default: 0] += 1 }
            remaining.removeAll {
                let hamming = FrameVisualSimilarity.hammingDistance($0.fingerprint, winner.fingerprint)
                return $0.id == winner.id || abs($0.time - winner.time) < 0.35 || hamming < 7
                    || (hamming < 18 && FrameVisualSimilarity.histogramDistance($0.histogram, winner.histogram) < 0.035)
            }
        }
        return selected
    }
}
