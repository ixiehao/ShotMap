#if NFP_LIBMPV_COMPATIBILITY
import AppKit
import Foundation
import NextFramePlayerKit
import XCTest
@testable import ShotMapApp

@MainActor
final class G1CompatibilityHandoffTests: XCTestCase {
    private func environment(_ key: String) throws -> URL {
        guard let value = ProcessInfo.processInfo.environment[key] else { throw XCTSkip("G1 trial runtime/fixture not configured") }
        return URL(fileURLWithPath: value)
    }

    private func runtime() throws -> CompatibilityRuntime {
        let root = try environment("NFP_G1_RUNTIME")
        let runtime = CompatibilityRuntime(configuration: BackendConfiguration(library: root.appendingPathComponent("runtime/lib/libmpv.2.dylib")), trustedRoot: root)
        XCTAssertTrue(runtime.trustedAvailable, runtime.trustedError ?? "")
        return runtime
    }

    private func waitFor(_ label: String, _ predicate: @MainActor () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(12))
        while ContinuousClock.now < deadline {
            if predicate() { return }
            try await Task.sleep(for: .milliseconds(30))
        }
        XCTFail("G1 timeout: \(label)")
        throw BackendError.timedOut
    }

    private func seek(_ window: CompatibilityWindow, seconds: Double, expected: Int, apply: Bool = true) async throws {
        let panel = window.panel
        if let native = window.window {
            native.level = .floating
            native.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            native.orderFrontRegardless()
            native.makeKey()
            if #available(macOS 14.0, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
            native.displayIfNeeded()
        }
        try await waitFor("compatibility ready") { panel.ready && !panel.isBusy && panel.surface.observed > 0 }
        panel.seekSlider.doubleValue = seconds
        _ = panel.seekSlider.sendAction(panel.seekSlider.action, to: panel.seekSlider.target)
        try await waitFor("confirmed frame \(expected)") { !panel.isBusy && panel.lastCommit?.frameIndex == expected && panel.surface.confirmedDisplayedGeneration == panel.lastCommit?.generation }
        if apply {
            XCTAssertTrue(panel.applyButton.isEnabled)
            panel.applyButton.performClick(nil)
        }
        print("G1_FRAME_CONFIRMED frame=\(expected) time=\(panel.lastCommit?.confirmedSourceTime ?? -1) decoder=\(panel.statusLabel.stringValue)")
    }
    func testShotMapBusinessHandoff() async throws {
        _ = NSApplication.shared
        let source = try environment("NFP_G1_FIXTURE")
        let bytes = try Data(contentsOf: source)
        var received: CapturedFrame?
        let window = try ShotMapG0Bridge.open(source: source, start: 0, runtime: try runtime()) { received = ShotMapG0Bridge.preview($0, id: 42) }
        defer { window.close() }
        try await seek(window, seconds: 2.101, expected: 63)
        let frame = try XCTUnwrap(received)
        XCTAssertEqual(frame.id, 42)
        XCTAssertEqual(frame.time, 2.1, accuracy: 0.001)
        XCTAssertNotNil(NSImage(data: frame.jpegData))
        // One short real hosted start exercises the changed window lifecycle.
        window.panel.unifiedButton.performClick(nil)
        window.panel.playButton.performClick(nil)
        try await waitFor("hosted unified playback") {
            window.panel.isUnifiedPlaybackActive && window.panel.unifiedPresented >= 3
                && window.panel.unifiedHardwareFrames > 0
        }
        print("G1_HOSTED_CONTINUOUS presented=\(window.panel.unifiedPresented) hardware=\(window.panel.unifiedHardwareFrames) dropped=\(window.panel.unifiedDroppedFrames)")
        window.panel.playButton.performClick(nil)
        try await waitFor("hosted pause") { !window.panel.isUnifiedPlaybackActive && !window.panel.isBusy }
        XCTAssertEqual(try Data(contentsOf: source), bytes)
        print("G1_SHOTMAP_HANDOFF_OK")
    }
}
#endif
