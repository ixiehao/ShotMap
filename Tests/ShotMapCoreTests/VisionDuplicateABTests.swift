import AVFoundation
import XCTest
@testable import ShotMapApp

final class VisionDuplicateABTests: XCTestCase {
    @MainActor
    func testExportLabelledCorpusWithCurrentVisionSetting() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let source = environment["SHOTMAP_VISION_AB_MEDIA_DIR"] else {
            throw XCTSkip("Set SHOTMAP_VISION_AB_MEDIA_DIR to run the local export benchmark")
        }
        let manager = FileManager.default
        let corpus = try manager.contentsOfDirectory(at: URL(fileURLWithPath: source), includingPropertiesForKeys: nil)
            .filter { SupportedVideoInput.accepts($0) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        XCTAssertGreaterThanOrEqual(corpus.count, 2)
        let working = manager.temporaryDirectory.appendingPathComponent("ShotMap-vision-ab-\(UUID())")
        try manager.createDirectory(at: working, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: working) }
        let jobs = try corpus.map { input in
            let copy = working.appendingPathComponent(input.lastPathComponent)
            try manager.copyItem(at: input, to: copy)
            return copy
        }

        let model = StoryboardViewModel()
        defer { model.cancelGeneration(); model.clearVideos() }
        model.language = .english
        model.gridSide = 3
        model.width = 1920
        model.format = .jpeg
        model.showTimestamps = true
        model.addVideos(jobs)
        print("VISION_AB_INPUTS " + jobs.map(\.lastPathComponent).joined(separator: ","))
        let start = ProcessInfo.processInfo.systemUptime
        model.generate()
        let deadline = start + 180
        while model.isProcessing && ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        let elapsed = ProcessInfo.processInfo.systemUptime - start

        XCTAssertFalse(model.isProcessing)
        XCTAssertTrue(model.failedJobs.isEmpty)
        XCTAssertEqual(model.completedPreviews.map { $0.sourceURL.lastPathComponent }, jobs.map(\.lastPathComponent))
        for preview in model.completedPreviews {
            XCTAssertEqual(preview.frameCount, 9)
            XCTAssertTrue(preview.settings.showTimestamps)
            let saved = try XCTUnwrap(preview.savedURL)
            let image = try XCTUnwrap(ImageCodec.cgImage(from: Data(contentsOf: saved)))
            XCTAssertEqual(image.width, 1920)
        }
        let arm = environment["SHOTMAP_EXPERIMENT_VISION_DEDUP"] == "1" ? "B" : "A"
        print("VISION_AB_BATCH arm=\(arm) completed=\(model.completedPreviews.count) seconds=\(elapsed)")
    }

    func testCroppedSameShotCanBeReplacedWithoutMergingTheNextShot() async throws {
        guard #available(macOS 14, *),
              let directory = ProcessInfo.processInfo.environment["SHOTMAP_VISION_AB_MEDIA_DIR"] else {
            throw XCTSkip("Use macOS 14 or later and the labelled A/B corpus")
        }
        let file = URL(fileURLWithPath: directory).appendingPathComponent("04-film-variants.mp4")
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
        generator.maximumSize = CGSize(width: 480, height: 480)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        var state = AutomaticFrameAnalysisState(policy: AutomaticFrameSamplingPolicy(duration: 30, targetCount: 2))
        for (id, second) in [0.4, 3.0, 5.2].enumerated() {
            let (image, pts) = try await generator.image(at: CMTime(seconds: second, preferredTimescale: 6_000))
            state.accept(id: id, pts: pts, image: image)
            try state.audit(id: id)
        }
        let pool = try (0..<3).map { try XCTUnwrap(state.records[$0]).descriptor }
        XCTAssertTrue(state.records.values.allSatisfy(\.isExportVerified))
        let review = AutomaticVisualDuplicateReview(state: state)
        XCTAssertTrue(review.confirmsDuplicate(pool[0], pool[1]))
        XCTAssertFalse(review.confirmsDuplicate(pool[1], pool[2]))

        let original = Array(pool.prefix(2))
        XCTAssertEqual(FrameSelection.improveVisualDiversity(original, pool: pool, count: 2).map(\.id), [0, 1])
        let revised = FrameSelection.improveVisualDiversity(original, pool: pool, count: 2,
            reviewDuplicate: review.confirmsDuplicate)
        XCTAssertEqual(revised.count, 2)
        XCTAssertTrue(revised.contains { $0.id == 2 })
    }

}
