import AVFoundation
import CryptoKit
import XCTest
@testable import ShotMapApp

/// Runs the same local, synthetic codec corpus against different native Kit
/// revisions. Unsupported inputs are reported with their normal failure class.
final class NativeFormatCoverageTests: XCTestCase {
    @MainActor
    func testLocalFormatMatrix() async throws {
        guard let directory = ProcessInfo.processInfo.environment["SHOTMAP_FORMAT_MATRIX_DIR"] else {
            throw XCTSkip("Set SHOTMAP_FORMAT_MATRIX_DIR to the synthetic codec corpus")
        }
        let urls = try FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: directory), includingPropertiesForKeys: nil
        ).filter { SupportedVideoInput.accepts($0) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        XCTAssertGreaterThanOrEqual(urls.count, 2)
        var successful = Set<String>()
        for url in urls {
            let asset = AVURLAsset(url: url)
            let duration = try? await asset.load(.duration).seconds
            let playable = (try? await asset.load(.isPlayable)) == true
            let original = try Data(contentsOf: url)
            var row: [String: String] = [
                "name": url.lastPathComponent, "playable": String(playable),
                "automatic": "unavailable", "manual": "unavailable", "seek": "unavailable"
            ]
            do {
                let result = try await VideoStoryboardAnalyzer().analyze(
                    videoURL: url, gridSide: 3, outputWidth: 1920,
                    progress: { _ in }, onPreviewFrame: { _, _, _ in }
                )
                XCTAssertEqual(result.frames.count, 9, url.lastPathComponent)
                XCTAssertEqual(result.frames.map(\.time), result.frames.map(\.time).sorted())
                let output = try StoryboardComposer.render(
                    result: result, settings: ExportSettings(gridSide: 3, format: .jpeg, width: 1920)
                )
                XCTAssertEqual(try XCTUnwrap(ImageCodec.cgImage(from: output)).width, 1920)
                row["automatic"] = "ok"
                row["timestamps"] = result.frames.map { String(format: "%.6f", $0.time) }.joined(separator: ",")
                row["exportSHA256"] = SHA256.hash(data: output).description
                successful.insert(url.lastPathComponent)
            } catch {
                row["automatic"] = String(describing: VideoFailure.classify(error, language: .english).kind)
            }
            if let duration, playable, duration.isFinite, duration > 0 {
                let playback = ManualVideoPlayback()
                defer { playback.stopAndRelease() }
                let target = duration / 2
                do {
                    let frame = try await ManualFrameExtractor.captureFrame(from: url, at: target, identifier: 1)
                    XCTAssertNotNil(ImageCodec.cgImage(from: frame.jpegData))
                    row["manual"] = "ok"
                    row["manualTime"] = String(format: "%.6f", frame.time)
                    row["manualSHA256"] = SHA256.hash(data: frame.jpegData).description
                } catch {
                    row["manual"] = String(describing: VideoFailure.classify(error, language: .english).kind)
                }
                playback.prepare(url: url)
                playback.seek(to: target)
                let deadline = ContinuousClock.now + .seconds(5)
                while ContinuousClock.now < deadline {
                    if playback.player.currentItem?.status == .readyToPlay,
                       abs(playback.player.currentTime().seconds - target) < 0.05 {
                        row["seek"] = "ok"
                        break
                    }
                    try await Task.sleep(for: .milliseconds(20))
                }
            }
            XCTAssertEqual(try Data(contentsOf: url), original)
            let details = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
            print("NATIVE_FORMAT_MATRIX \(String(decoding: details, as: UTF8.self))")
        }
        for expected in ["mp4-h264-aac.mp4", "mov-h264.mov"] where urls.contains(where: { $0.lastPathComponent == expected }) {
            XCTAssertTrue(successful.contains(expected), "Expected native storyboard generation: \(expected)")
        }
        XCTAssertFalse(successful.isEmpty)
    }
}
