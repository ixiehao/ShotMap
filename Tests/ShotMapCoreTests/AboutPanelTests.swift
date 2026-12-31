import AppKit
import XCTest
@testable import ShotMapApp

final class AboutPanelTests: XCTestCase {
    func testClipboardTextOnlyIncludesADistinctBuild() throws {
        for (info, expected) in [
            (["CFBundleShortVersionString": "0.2.20", "CFBundleVersion": "30"], "ShotMap 0.2.20 (30)"),
            (["CFBundleShortVersionString": "0.2.20", "CFBundleVersion": "0.2.20"], "ShotMap 0.2.20"),
            (["CFBundleShortVersionString": "0.2.20", "CFBundleVersion": " "], "ShotMap 0.2.20"),
            (["CFBundleVersion": "30"], "ShotMap 30")
        ] {
            let version = try XCTUnwrap(AboutVersion(info: info))
            XCTAssertEqual(version.clipboardText(product: "ShotMap"), expected)
        }
        XCTAssertNil(AboutVersion(info: [:]))
    }

    func testOfficialDestinationsForEveryLanguage() {
        let site = "https://ixiehao.github.io/ClipArray/"
        XCTAssertEqual(AppLanguage.allCases.map { ProjectLinks.website(for: $0).absoluteString },
                       ["", "zh/", "fr/", "ru/", "es/", "ja/", "ko/"].map { site + $0 })
        XCTAssertEqual(ProjectLinks.repository.absoluteString, "https://github.com/ixiehao/ClipArray")
        XCTAssertEqual(ProjectLinks.issues.absoluteString, "https://github.com/ixiehao/ClipArray/issues/new/choose")
        XCTAssertEqual(ProjectLinks.author.absoluteString, "https://github.com/ixiehao")
    }

    @MainActor
    func testCopiesExactPlainTextToAnIsolatedPasteboard() throws {
        let version = try XCTUnwrap(AboutVersion(info: [
            "CFBundleShortVersionString": "0.2.20", "CFBundleVersion": "30"
        ]))
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        XCTAssertTrue(version.copy(product: "ShotMap", to: pasteboard))
        XCTAssertEqual(pasteboard.string(forType: .string), "ShotMap 0.2.20 (30)")
    }
}
