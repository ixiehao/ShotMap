import XCTest
@testable import ShotMapApp

final class GeneratedStoryboardCacheTests: XCTestCase {
    func testRenderChangesReuseFramesButSettingsAndFileReplacementInvalidateKey() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("clip.mov")
        try Data([1]).write(to: url, options: .atomic)

        var settings = ExportSettings(gridSide: 3, width: 1920)
        let first = try XCTUnwrap(GeneratedStoryboardCache.Key(source: url, settings: settings, recognitionLevel: .standard))
        var cache = GeneratedStoryboardCache()
        cache.insert(makeResult(url, duration: 600), for: first)

        settings.showTimestamps.toggle()
        let renderChange = try XCTUnwrap(GeneratedStoryboardCache.Key(source: url, settings: settings, recognitionLevel: .standard))
        XCTAssertNotNil(cache.result(for: renderChange))
        let gridChange = ExportSettings(gridSide: 4, width: 1920)
        let widthChange = ExportSettings(gridSide: 3, width: 3840)
        XCTAssertNil(cache.result(for: try XCTUnwrap(GeneratedStoryboardCache.Key(
            source: url, settings: gridChange, recognitionLevel: .standard))))
        XCTAssertNil(cache.result(for: try XCTUnwrap(GeneratedStoryboardCache.Key(
            source: url, settings: widthChange, recognitionLevel: .standard))))
        XCTAssertNil(cache.result(for: try XCTUnwrap(GeneratedStoryboardCache.Key(
            source: url, settings: settings, recognitionLevel: .vision))))
        XCTAssertNil(cache.result(for: try XCTUnwrap(GeneratedStoryboardCache.Key(
            source: url, settings: settings, recognitionLevel: .fast))))

        let oldDate = try XCTUnwrap(url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        try Data([2]).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: url.path)
        let replacement = try XCTUnwrap(GeneratedStoryboardCache.Key(source: url, settings: settings, recognitionLevel: .standard))
        XCTAssertFalse(first.sourceMatches)
        XCTAssertNil(cache.result(for: replacement))
        XCTAssertNil(cache.result(for: first))
    }

    func testBoundedCacheKeepsTheLongerVideosAndClearsFrames() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let settings = ExportSettings(gridSide: 3, width: 1920)
        let items = try [60.0, 1_200, 900, 30].enumerated().map { index, duration in
            let url = directory.appendingPathComponent("clip-\(index).mov")
            try Data([1]).write(to: url)
            let key = try XCTUnwrap(GeneratedStoryboardCache.Key(source: url, settings: settings, recognitionLevel: .standard))
            return (key, makeResult(url, duration: duration))
        }
        var cache = GeneratedStoryboardCache(byteLimit: 8, entryLimit: 3)
        for (key, result) in items { cache.insert(result, for: key) }
        XCTAssertNil(cache.result(for: items[0].0))
        XCTAssertEqual(cache.result(for: items[1].0)?.duration, 1_200)
        XCTAssertEqual(cache.result(for: items[2].0)?.duration, 900)
        XCTAssertNil(cache.result(for: items[3].0))
        cache.removeAll()
        XCTAssertNil(cache.result(for: items[1].0))
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ShotMapAnalysisCache-\(UUID())")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeResult(_ url: URL, duration: Double) -> StoryboardResult {
        StoryboardResult(frames: [CapturedFrame(id: 1, time: 1, jpegData: Data([1, 2, 3, 4]))],
                         sourceURL: url, duration: duration)
    }
}
