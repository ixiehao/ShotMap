import AppKit
import AVFoundation
import SwiftUI
import XCTest
@testable import ShotMapApp

final class ManualEditorLayoutTests: XCTestCase {
    func testPortraitGridShowsFiveOrSixWholeFramesAtSupportedWidths() {
        for (width, expectedColumns) in [(CGFloat(1_000), 5), (CGFloat(1_280), 6), (CGFloat(1_920), 6)] {
            let columns = ManualEditorLayout.candidateColumnCount(availableWidth: width, sourceAspectRatio: 9.0 / 16)
            XCTAssertEqual(columns, expectedColumns)
            let cell = ManualEditorLayout.candidateTileWidth(availableWidth: width, columns: columns)
            XCTAssertEqual(cell * CGFloat(columns) + ManualEditorLayout.candidateGap * CGFloat(columns - 1) + ManualEditorLayout.horizontalInset * 2, width, accuracy: 0.001)
            if width <= 1_280 {
                let remainingHeight = (width == 1_000 ? CGFloat(680) : CGFloat(800))
                    - ManualEditorLayout.workspaceHeight(mediaHeight: ManualEditorLayout.mediaHeight(availableHeight: width == 1_000 ? 680 : 800))
                    - ManualEditorLayout.candidateGridBottom - ManualEditorLayout.candidateGridTop
                XCTAssertLessThan(cell / (9.0 / 16), remainingHeight, "One full portrait row must fit without a footer")
            }
        }
    }

    func testLandscapeGridRetainsLargerThumbnails() {
        XCTAssertEqual(ManualEditorLayout.candidateColumnCount(availableWidth: 1_280, sourceAspectRatio: 16.0 / 9), 4)
        XCTAssertEqual(ManualEditorLayout.candidateColumnCount(availableWidth: 1_000, sourceAspectRatio: 16.0 / 9), 3)
    }

    @MainActor
    func testFullToolbarFitsAllSevenLanguagesAnd64FramesAtSupportedSizes() {
        for language in AppLanguage.allCases {
            let toolbar = ManualEditorToolbarLayout {
                HStack(spacing: ManualEditorLayout.toolbarGap) {
                    Color.clear.frame(width: ManualEditorLayout.playbackButtonWidth, height: ManualEditorLayout.compactControlHeight)
                    Text("64 / 64")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .padding(.horizontal, 2)
                    toolbarLabel(language.text("editor.smartSelect.short"))
                    toolbarLabel(language.text("editor.regenerate.short"))
                }
                .fixedSize()
                .frame(height: ManualEditorLayout.toolbarHeight)

                HStack(spacing: ManualEditorLayout.toolbarGap) {
                    toolbarLabel(language.text("editor.cancel"), minimumWidth: 64)
                    toolbarLabel(language.text("editor.apply.short"), minimumWidth: 76, weight: .semibold)
                }
                .fixedSize()
            }
            let host = NSHostingView(rootView: toolbar.frame(width: 520))
            XCTAssertEqual(host.fittingSize.height, ManualEditorLayout.toolbarHeight, language.rawValue)
        }
    }

    @MainActor
    func testToolbarFitsWorkingAndCommitGroupsInTwoRowsWhenNarrow() {
        let toolbar = ManualEditorToolbarLayout {
            Color.clear.frame(width: 370, height: ManualEditorLayout.toolbarHeight)
            Color.clear.frame(width: 140, height: ManualEditorLayout.compactControlHeight)
        }
        XCTAssertEqual(NSHostingView(rootView: toolbar.frame(width: 600)).fittingSize.height, 36)
        XCTAssertEqual(NSHostingView(rootView: toolbar.frame(width: 520)).fittingSize.height, 72)
    }

    private func toolbarLabel(_ title: String, minimumWidth: CGFloat = 0, weight: Font.Weight = .medium) -> some View {
        Text(title)
            .font(.system(size: 12, weight: weight))
            .fixedSize()
            .padding(.horizontal, ManualEditorLayout.actionHorizontalInset)
            .frame(minWidth: minimumWidth)
            .frame(height: ManualEditorLayout.compactControlHeight)
    }

    @MainActor
    func testFloatingAddStaysInsideNavigationHitAreaAndClearOfRealEndpointLabels() {
        XCTAssertGreaterThanOrEqual(ManualEditorLayout.floatingAddTop, ManualEditorLayout.scrubberHeight)
        XCTAssertEqual(ManualEditorLayout.floatingAddTop + ManualEditorLayout.floatingAddHeight, ManualEditorLayout.navigationHeight)
        let duration = 360_000.0
        let timeFont = NSFont.monospacedSystemFont(ofSize: 10, weight: .medium)
        let endpointWidth = ceil(max(
            (TimestampFormatter.string(for: 0) as NSString).size(withAttributes: [.font: timeFont]).width,
            (TimestampFormatter.string(for: duration) as NSString).size(withAttributes: [.font: timeFont]).width
        )) + 8
        for language in AppLanguage.allCases {
            let title = language.text("editor.addCurrentFrame.short") as NSString
            let buttonWidth = ceil(title.size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold)]).width) + 24
            for time in [0.0, duration / 2, duration] {
                let x = ManualTimelineGeometry.insertionOrigin(
                    time: time, duration: duration, width: 520,
                    buttonWidth: buttonWidth, endpointWidth: endpointWidth
                )
                XCTAssertGreaterThanOrEqual(x, endpointWidth, language.rawValue)
                XCTAssertLessThanOrEqual(x + buttonWidth, 520 - endpointWidth, language.rawValue)
            }
        }
    }

    @MainActor
    func testPlayerLetterboxAdoptsThemeColorWithoutCroppingTheVideo() throws {
        let player = AVPlayer()
        let light = NSColor(calibratedRed: 0.898, green: 0.910, blue: 0.922, alpha: 1)
        let view = ManualVideoSurface(player: player, fillColor: light)
        let layer = try XCTUnwrap(view.layer as? AVPlayerLayer)
        XCTAssertTrue(layer.player === player)
        XCTAssertEqual(layer.videoGravity, .resizeAspect)
        XCTAssertEqual(try XCTUnwrap(layer.backgroundColor), light.cgColor)
        let dark = NSColor(calibratedRed: 0.141, green: 0.165, blue: 0.196, alpha: 1)
        view.update(player: player, fillColor: dark)
        XCTAssertTrue(layer.player === player)
        XCTAssertEqual(try XCTUnwrap(layer.backgroundColor), dark.cgColor)
    }
}
