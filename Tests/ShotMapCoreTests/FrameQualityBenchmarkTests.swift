import Accelerate
import AVFoundation
import CoreGraphics
import XCTest
@testable import ShotMapApp

/// Reproducible automatic-selection quality benchmark built from generated
/// media. Ground truth comes from labeled synthetic scenes: clear, near-black,
/// isotropic blur, directional motion blur, and near-duplicate exposure/pan
/// variants. No repository, network, or user media is required.
///
/// The default case is a fast, deterministic quality gate. The opt-in case
/// also encodes a synthetic H.264 clip and runs the complete automatic
/// pipeline:
///
/// ```sh
/// SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK=1 swift test --filter FrameQualityBenchmarkTests
/// ```
final class FrameQualityBenchmarkTests: XCTestCase {
    private static let gridCount = 9

    func testSyntheticFrameQualityBenchmark() async throws {
        let scenes = (0..<12).map { FrameQualityBenchmarkFixtures.clearScene($0) }

        let clearRejected = scenes.filter {
            FrameQualityAnalyzer.assess(image: $0).rejection != nil
        }.count
        let blackRejected = (0..<9).filter {
            FrameQualityAnalyzer.assess(image: FrameQualityBenchmarkFixtures.blackFrame(variation: $0)).rejection == .blank
        }.count

        let blurScenes = Array(scenes.prefix(8))
        let blurRadii = [6.0, 10.0, 14.0, 20.0]
        var blurTotal = 0
        var blurRejected = 0
        for scene in blurScenes {
            for radius in blurRadii {
                blurTotal += 1
                let image = try FrameQualityBenchmarkFixtures.blurred(scene, radius: radius)
                let rejection = FrameQualityAnalyzer.assess(image: image).rejection
                if rejection == .severelyBlurred || rejection == .blank { blurRejected += 1 }
            }
        }

        // Motion blur smears one axis while keeping the perpendicular axis
        // crisp. A radius of 1 still applies the minimal 3-tap box blur.
        let motionScenes = Array(scenes.prefix(8))
        let motionAxes = [(22.0, 1.0), (1.0, 22.0)]
        var motionTotal = 0
        var motionRejected = 0
        for scene in motionScenes {
            for axis in motionAxes {
                motionTotal += 1
                let image = try FrameQualityBenchmarkFixtures.blurred(scene, radius: axis.0, verticalRadius: axis.1)
                let rejection = FrameQualityAnalyzer.assess(image: image).rejection
                if rejection == .severelyBlurred || rejection == .blank { motionRejected += 1 }
            }
        }

        // Valid sparse or smooth compositions must not be mistaken for blur:
        // a soft sky/horizon gradient, a sharp horizon with a bright subject,
        // and crisp one-axis stripe patterns.
        let guardImages = [
            FrameQualityBenchmarkFixtures.horizonScene(style: 0),
            FrameQualityBenchmarkFixtures.horizonScene(style: 1),
            FrameQualityBenchmarkFixtures.stripeScene(vertical: true),
            FrameQualityBenchmarkFixtures.stripeScene(vertical: false)
        ]
        let guardRejected = guardImages.filter {
            FrameQualityAnalyzer.assess(image: $0).rejection != nil
        }.count

        XCTAssertEqual(clearRejected, 0, "Clear scenes must remain eligible")
        XCTAssertEqual(blackRejected, 9, "Solid near-black frames must be rejected as blank")
        XCTAssertEqual(blurRejected, blurTotal, "Isotropic severe blur must be rejected")
        XCTAssertEqual(motionRejected, motionTotal, "Directional motion blur must be rejected")
        XCTAssertEqual(guardRejected, 0, "Smooth gradients, sharp horizons and crisp stripes remain eligible")

        // Selection-level corpus: 12 distinct scenes with three near-identical
        // exposure/pan versions each, plus black and blurred candidates. A 3x3
        // sheet must not return black or blurred frames, nor two frames from
        // the same base scene.
        var pool: [(descriptor: FrameDescriptor, label: String, scene: Int)] = []
        var clock = 0.0
        func append(_ image: CGImage, label: String, scene: Int) {
            let metrics = PixelMetrics.make(from: image)
            var descriptor = FrameDescriptor(id: pool.count, time: clock, histogram: metrics.histogram,
                luminance: metrics.luminance, blackRatio: metrics.blackRatio, brightRatio: metrics.brightRatio,
                dominantToneRatio: metrics.dominantToneRatio, sharpness: metrics.sharpness,
                fingerprint: metrics.fingerprint, previewData: nil)
            descriptor.qualityEvidence = FrameQualityAnalyzer.assess(image: image)
            pool.append((descriptor, label, scene))
            clock += 1.0
        }
        for (index, scene) in scenes.enumerated() {
            append(scene, label: "clear", scene: index)
            append(try FrameQualityBenchmarkFixtures.exposureVariant(scene, brightness: 0.02), label: "clear", scene: index)
            append(try FrameQualityBenchmarkFixtures.shifted(scene, dx: 12, dy: 6), label: "clear", scene: index)
        }
        for index in 0..<6 {
            append(try FrameQualityBenchmarkFixtures.blurred(scenes[index], radius: 14), label: "blur", scene: index)
            append(FrameQualityBenchmarkFixtures.blackFrame(variation: index), label: "black", scene: index)
        }
        let selected = FrameSelection.chooseFrames(from: pool.map(\.descriptor), count: Self.gridCount)
        let selectedLabels = selected.map { descriptor in
            pool.first { $0.descriptor.id == descriptor.id }!
        }
        let blackSelected = selectedLabels.filter { $0.label == "black" }.count
        let blurSelected = selectedLabels.filter { $0.label == "blur" }.count
        let duplicatePairs = selectedLabels.enumerated().reduce(0) { result, pair in
            result + selectedLabels.dropFirst(pair.offset + 1).filter { $0.scene == pair.element.scene }.count
        }
        let uniqueScenes = Set(selectedLabels.map(\.scene)).count

        XCTAssertEqual(selected.count, Self.gridCount)
        XCTAssertEqual(blackSelected, 0)
        XCTAssertEqual(blurSelected, 0)
        XCTAssertEqual(duplicatePairs, 0)
        XCTAssertEqual(uniqueScenes, Self.gridCount)

        print("FRAME_QUALITY_BENCHMARK clear_rejected=\(clearRejected)/\(scenes.count) black_rejected=\(blackRejected)/9 blur_rejected=\(blurRejected)/\(blurTotal) motion_blur_rejected=\(motionRejected)/\(motionTotal) valid_guard_rejected=\(guardRejected)/\(guardImages.count) selection_black=\(blackSelected) selection_blur=\(blurSelected) duplicate_pairs=\(duplicatePairs) unique_scenes=\(uniqueScenes)")

        if ProcessInfo.processInfo.environment["SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK"] == "1" {
            try await runEndToEndBenchmark()
        }
    }

    func testEncodedShortScenesDuringStaticOpening() async throws {
        guard ProcessInfo.processInfo.environment["SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK"] == "1" else {
            throw XCTSkip("Set SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK=1 to encode the synthetic media")
        }
        let (directory, retained) = try fixtureDirectory()
        defer { if !retained { try? FileManager.default.removeItem(at: directory) } }
        let source = directory.appendingPathComponent("static-opening.mov")
        let segments = try await FrameQualityBenchmarkFixtures.writeSceneCoverageVideo(to: source)
        if retained {
            try JSONEncoder().encode(segments).write(to: source.deletingPathExtension().appendingPathExtension("json"))
        }

        let clock = ContinuousClock()
        let start = clock.now
        let result = try await VideoStoryboardAnalyzer().analyze(
            videoURL: source, gridSide: 3, outputWidth: 1920,
            progress: { _ in }, onPreviewFrame: { _, _, _ in }
        )
        let seconds = start.duration(to: clock.now).components
        let elapsed = Double(seconds.seconds) + Double(seconds.attoseconds) / 1e18
        let picks = try result.frames.map { frame in
            try XCTUnwrap(segments.first { $0.range.contains(frame.time) })
        }
        let usable = picks.filter { $0.scene >= 0 }
        let covered = Set(usable.map(\.scene))
        let missing = Set(0..<Self.gridCount).subtracting(covered).sorted()
        var sceneCounts: [Int: Int] = [:]
        for pick in usable { sceneCounts[pick.scene, default: 0] += 1 }
        let duplicatePairs = sceneCounts.values.reduce(0) { total, count in
            total + count * (count - 1) / 2
        }
        let black = picks.filter { $0.label == "black" }.count
        let blurred = picks.filter { $0.label == "blur" }.count
        let detail = zip(picks, result.frames).map { scene, frame in
            "\(scene.label):\(scene.scene)@\(String(format: "%.3f", frame.time))"
        }
        print("FRAME_SCENE_COVERAGE selected=\(picks.count) misses=\(missing) duplicate_pairs=\(duplicatePairs) black=\(black) blur=\(blurred) replacements=\(missing.count) elapsed_s=\(String(format: "%.3f", elapsed)) picks=\(detail)")
        XCTAssertEqual(result.frames.count, Self.gridCount)
        XCTAssertEqual(missing, [], "Short and dark scenes must stay represented")
        XCTAssertEqual(duplicatePairs, 0)
        XCTAssertEqual(black, 0)
        XCTAssertEqual(blurred, 0)
        for frame in result.frames {
            XCTAssertEqual(frame.time * 15, (frame.time * 15).rounded(), accuracy: 0.0001)
        }
        XCTAssertEqual(result.frames.map(\.time), result.frames.map(\.time).sorted())
    }

    /// Encodes a synthetic H.264 clip with nine clear scenes plus inserted
    /// black, severely blurred and near-duplicate segments, then checks the
    /// complete automatic pipeline output against the generated timeline.
    private func runEndToEndBenchmark() async throws {
        let (directory, retained) = try fixtureDirectory()
        defer { if !retained { try? FileManager.default.removeItem(at: directory) } }
        let source = directory.appendingPathComponent("synthetic-benchmark.mov")
        let segments = try await FrameQualityBenchmarkFixtures.writeVideo(to: source)
        if retained {
            try JSONEncoder().encode(segments).write(to: source.deletingPathExtension().appendingPathExtension("json"))
        }
        let result = try await VideoStoryboardAnalyzer().analyze(
            videoURL: source, gridSide: 3, outputWidth: 1920,
            progress: { _ in }, onPreviewFrame: { _, _, _ in }
        )
        let picks = result.frames.map { frame -> (segment: FrameQualityBenchmarkFixtures.Segment, time: Double) in
            let segment = segments.first { $0.range.contains(frame.time) } ?? segments[segments.count - 1]
            return (segment, frame.time)
        }
        let blackSelected = picks.filter { $0.segment.label == "black" }.count
        let blurSelected = picks.filter { $0.segment.label == "blur" }.count
        let nearSelected = picks.filter { $0.segment.label == "near" }.count
        let sceneCounts = Dictionary(grouping: picks, by: { $0.segment.scene }).mapValues(\.count)
        let duplicatePairs = sceneCounts.values.reduce(0) { partial, count in
            partial + max(0, count * (count - 1) / 2)
        }
        let uniqueScenes = sceneCounts.count
        let detail = picks.map { "\($0.segment.label):\($0.segment.scene)@\(String(format: "%.2f", $0.time))" }

        XCTAssertEqual(result.frames.count, Self.gridCount)
        XCTAssertEqual(blackSelected, 0, "Black segments must not reach the automatic sheet")
        XCTAssertEqual(blurSelected, 0, "Blurred segments must not reach the automatic sheet")
        XCTAssertEqual(duplicatePairs, 0, "The same generated scene must not fill two slots")
        XCTAssertEqual(uniqueScenes, Self.gridCount, "Nine distinct scenes must cover the 3x3 sheet")
        print("FRAME_QUALITY_BENCHMARK_E2E selected=\(result.frames.count) black=\(blackSelected) blur=\(blurSelected) near_representatives=\(nearSelected) duplicate_pairs=\(duplicatePairs) unique_scenes=\(uniqueScenes) picks=\(detail)")
    }

    private func fixtureDirectory() throws -> (URL, Bool) {
        let manager = FileManager.default
        let exportRoot = ProcessInfo.processInfo.environment["SHOTMAP_FRAME_QUALITY_MEDIA_DIR"]
        let directory = (exportRoot.map { URL(fileURLWithPath: $0) } ?? manager.temporaryDirectory)
            .appendingPathComponent("ShotMap-frame-quality-\(UUID())", isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        return (directory, exportRoot != nil)
    }
}

enum FrameQualityBenchmarkFixtures {
    struct Segment: Encodable {
        let label: String
        let scene: Int
        let range: Range<Double>
    }

    /// Deterministic high-detail landscape used as "clear" ground truth.
    static func clearScene(_ index: Int, width: Int = 320, height: Int = 180) -> CGImage {
        var state = UInt64(index &+ 1) &* 0x9E37_79B9_7F4A_7C15 &+ 17
        func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state
        }
        func unit() -> Double { Double(next() % 10_000) / 9_999 }
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let base = 0.12 + 0.55 * unit()
        context.setFillColor(gray: base, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for band in 0..<6 {
            let level = min(0.98, max(0.02, base + (unit() - 0.5) * 0.6))
            context.setFillColor(gray: level, alpha: 1)
            let x = Double(band) * Double(width) / 6
            context.fill(CGRect(x: x, y: 0, width: Double(width) / 12, height: Double(height)))
        }
        let checkerCell = 12 + Int(next() % 8)
        let checkerX = Int(next() % UInt64(max(1, width - checkerCell * 5)))
        let checkerY = Int(next() % UInt64(max(1, height - checkerCell * 4)))
        for row in 0..<4 {
            for column in 0..<5 {
                let dark = (row + column).isMultiple(of: 2)
                context.setFillColor(gray: dark ? 0.04 : 0.96, alpha: 1)
                context.fill(CGRect(x: checkerX + column * checkerCell, y: checkerY + row * checkerCell,
                    width: checkerCell, height: checkerCell))
            }
        }
        for _ in 0..<9 {
            let radius = 14 + Double(next() % 34)
            let x = Double(next() % UInt64(width))
            let y = Double(next() % UInt64(height))
            let level = unit() < 0.5 ? 0.03 + unit() * 0.12 : 0.80 + unit() * 0.18
            context.setFillColor(gray: level, alpha: 1)
            context.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
        for _ in 0..<5 {
            let level = 0.05 + unit() * 0.9
            context.setFillColor(gray: level, alpha: 1)
            let w = 18 + Double(next() % 90), h = 12 + Double(next() % 60)
            let x = Double(next() % UInt64(max(1, width)))
            let y = Double(next() % UInt64(max(1, height)))
            context.fill(CGRect(x: x, y: y, width: w, height: h))
        }
        return context.makeImage()!
    }

    static func blackFrame(variation: Int, width: Int = 320, height: Int = 180) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let level = Double(variation % 4) * 0.004
        context.setFillColor(gray: level, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    /// Valid smooth horizon/sky gradient and sharp-horizon reference scenes.
    static func horizonScene(style: Int) -> CGImage {
        let width = 320, height = 180
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for y in 0..<height {
            let t = Double(y) / Double(height - 1)
            let level: Double
            if style == 0 {
                level = 0.12 + 0.78 * (1 - t) * (1 - t)
            } else {
                level = t < 0.45 ? 0.18 : (t < 0.52 ? 0.70 : 0.30)
            }
            context.setFillColor(gray: level, alpha: 1)
            context.fill(CGRect(x: 0, y: y, width: width, height: 1))
        }
        if style == 1 {
            context.setFillColor(gray: 0.96, alpha: 1)
            context.fill(CGRect(x: 150, y: 120, width: 26, height: 26))
        }
        return context.makeImage()!
    }

    /// Valid high-frequency pattern that is crisp on only one axis.
    static func stripeScene(vertical: Bool) -> CGImage {
        let width = 320, height = 180
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(gray: 0.25, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: 0.88, alpha: 1)
        for index in stride(from: 0, to: vertical ? width : height, by: 24) {
            context.fill(vertical ? CGRect(x: index, y: 0, width: 8, height: height)
                : CGRect(x: 0, y: index, width: width, height: 8))
        }
        return context.makeImage()!
    }

    /// CPU box-blur passes keep this benchmark independent of GPU services.
    /// A radius of 1 applies the minimal 3-tap box on that axis, producing
    /// directional motion blur rather than a uniformly blurred frame.
    static func blurred(_ image: CGImage, radius: Double, verticalRadius: Double? = nil) throws -> CGImage {
        let width = image.width, height = image.height, rowBytes = width * 4
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: rowBytes, space: colorSpace, bitmapInfo: bitmapInfo))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let sourceData = try XCTUnwrap(context.data)
        let scratch = UnsafeMutableRawPointer.allocate(byteCount: rowBytes * height, alignment: 64)
        defer { scratch.deallocate() }
        var source = vImage_Buffer(data: sourceData, height: vImagePixelCount(height),
            width: vImagePixelCount(width), rowBytes: rowBytes)
        var destination = vImage_Buffer(data: scratch, height: source.height, width: source.width, rowBytes: rowBytes)
        let horizontalKernel = UInt32(max(1, Int((radius * 2).rounded()) | 1))
        let verticalKernel = UInt32(max(1, Int(((verticalRadius ?? radius) * 2).rounded()) | 1))
        for _ in 0..<3 {
            let status = vImageBoxConvolve_ARGB8888(&source, &destination, nil, 0, 0,
                verticalKernel, horizontalKernel, nil, vImage_Flags(kvImageEdgeExtend))
            guard status == kvImageNoError else {
                throw NSError(domain: "FrameQualityBenchmark", code: Int(status))
            }
            swap(&source, &destination)
        }
        let data = Data(bytes: source.data, count: rowBytes * height)
        let provider = try XCTUnwrap(CGDataProvider(data: data as CFData))
        return try XCTUnwrap(CGImage(width: width, height: height, bitsPerComponent: 8,
            bitsPerPixel: 32, bytesPerRow: rowBytes, space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo), provider: provider,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }

    /// Same shot with a small camera pan; content stays the same scene.
    static func shifted(_ image: CGImage, dx: Int, dy: Int) throws -> CGImage {
        let width = image.width, height = image.height, rowBytes = width * 4
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: rowBytes, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(gray: 0.05, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: dx, y: dy, width: width, height: height))
        return try XCTUnwrap(context.makeImage())
    }

    /// Same composition with a small global brightness shift, like exposure
    /// drift inside one static shot.
    static func exposureVariant(_ image: CGImage, brightness: Double) throws -> CGImage {
        let width = image.width, height = image.height, rowBytes = width * 4
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: rowBytes, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: brightness > 0 ? 1 : 0, alpha: abs(brightness))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try XCTUnwrap(context.makeImage())
    }

    /// Writes nine clear scenes plus inserted black, blurred and near-duplicate
    /// segments. Each clear scene appears once so a 3x3 sheet must cover all
    /// nine scenes; a near variant shares its source scene identity.
    static func writeVideo(to url: URL) async throws -> [Segment] {
        let width = 480, height = 270, fps: Int32 = 15
        let clearScenes = (0..<9).map { clearScene($0, width: width, height: height) }
        var plan: [Shot] = []
        for (index, scene) in clearScenes.enumerated() {
            plan.append(Shot(label: "clear", scene: index, image: scene, frameCount: 24))
            switch index % 3 {
            case 0:
                plan.append(Shot(label: "black", scene: index,
                    image: blackFrame(variation: index, width: width, height: height), frameCount: 24))
            case 1:
                plan.append(Shot(label: "blur", scene: index, image: try blurred(scene, radius: 14), frameCount: 24))
            default:
                plan.append(Shot(label: "near", scene: index,
                    image: try exposureVariant(scene, brightness: 0.03), frameCount: 24))
            }
        }
        return try await writeVideo(to: url, plan: plan, width: width, height: height, fps: fps)
    }

    /// A 32-second clip. Three short insert shots interrupt the same static
    /// opening; the middle insert stays dark while retaining its sharp edges.
    static func writeSceneCoverageVideo(to url: URL) async throws -> [Segment] {
        let width = 480, height = 270, fps: Int32 = 15
        let clear = (0..<9).map { clearScene($0, width: width, height: height) }
        let dark = try exposureVariant(clear[2], brightness: -0.70)
        let near = try exposureVariant(clear[0], brightness: 0.03)
        let black = blackFrame(variation: 0, width: width, height: height)
        let blur = try blurred(clear[4], radius: 22, verticalRadius: 1)
        let plan = [
            Shot(label: "opening", scene: 0, image: clear[0], frameCount: 58),
            Shot(label: "short", scene: 1, image: clear[1], frameCount: 5),
            Shot(label: "opening", scene: 0, image: clear[0], frameCount: 55),
            Shot(label: "dark", scene: 2, image: dark, frameCount: 5),
            Shot(label: "opening", scene: 0, image: clear[0], frameCount: 55),
            Shot(label: "short", scene: 3, image: clear[3], frameCount: 5),
            Shot(label: "near", scene: 0, image: near, frameCount: 57),
            Shot(label: "clear", scene: 4, image: clear[4], frameCount: 38),
            Shot(label: "blur", scene: -1, image: blur, frameCount: 12),
            Shot(label: "clear", scene: 5, image: clear[5], frameCount: 42),
            Shot(label: "black", scene: -1, image: black, frameCount: 12),
            Shot(label: "clear", scene: 6, image: clear[6], frameCount: 44),
            Shot(label: "clear", scene: 7, image: clear[7], frameCount: 46),
            Shot(label: "clear", scene: 8, image: clear[8], frameCount: 46)
        ]
        return try await writeVideo(to: url, plan: plan, width: width, height: height, fps: fps)
    }

    private struct Shot {
        let label: String
        let scene: Int
        let image: CGImage
        let frameCount: Int
    }

    private static func writeVideo(to url: URL, plan: [Shot], width: Int, height: Int, fps: Int32) async throws -> [Segment] {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 3_000_000]
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height
        ])
        guard writer.canAdd(input) else { throw NSError(domain: "FrameQualityBenchmark", code: 1) }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? NSError(domain: "FrameQualityBenchmark", code: 2) }
        writer.startSession(atSourceTime: .zero)
        var segments: [Segment] = []
        var frameIndex = 0
        for item in plan {
            let start = Double(frameIndex) / Double(fps)
            let end = Double(frameIndex + item.frameCount) / Double(fps)
            segments.append(Segment(label: item.label, scene: item.scene, range: start..<end))
            for _ in 0..<item.frameCount {
                while !input.isReadyForMoreMediaData {
                    if let error = writer.error { throw error }
                    try Task.checkCancellation()
                    try await Task.sleep(nanoseconds: 1_000_000)
                }
                let buffer = try pixelBuffer(image: item.image, width: width, height: height)
                let time = CMTime(value: CMTimeValue(frameIndex), timescale: fps)
                guard adaptor.append(buffer, withPresentationTime: time) else {
                    throw writer.error ?? NSError(domain: "FrameQualityBenchmark", code: 3)
                }
                frameIndex += 1
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frameIndex), timescale: fps))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? NSError(domain: "FrameQualityBenchmark", code: 4) }
        return segments
    }

    private static func pixelBuffer(image: CGImage, width: Int, height: Int) throws -> CVPixelBuffer {
        var optional: CVPixelBuffer?
        let status = CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &optional)
        guard status == kCVReturnSuccess, let buffer = optional else {
            throw NSError(domain: "FrameQualityBenchmark", code: 5)
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else {
            throw NSError(domain: "FrameQualityBenchmark", code: 6)
        }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: stride, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }
}
