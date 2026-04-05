import AppKit
import XCTest
@testable import FastPromptMac

final class SettingsChromeTests: XCTestCase {
    func testBasicChromeUsesCompactNativeMetrics() {
        XCTAssertEqual(SettingsChrome.Metrics.minWindowWidth, 920)
        XCTAssertEqual(SettingsChrome.Metrics.minWindowHeight, 620)
        XCTAssertEqual(SettingsChrome.Metrics.sidebarWidth, 300)
        XCTAssertEqual(SettingsChrome.Metrics.promptRowSpacing, 0)
        XCTAssertEqual(SettingsChrome.Metrics.promptRowCornerRadius, 6)
    }

    func testBasicChromeDisablesExtraMotion() {
        XCTAssertEqual(SettingsChrome.Metrics.sectionAnimationDuration, 0, accuracy: 0.001)
        XCTAssertEqual(SettingsChrome.Metrics.pressScale, 1, accuracy: 0.0001)
    }

    func testEditorDoesNotUseHeroHeader() {
        XCTAssertFalse(SettingsChrome.Layout.showsEditorHeader)
    }

    func testPromptRowsDoNotRenderLeadingGlyph() {
        XCTAssertFalse(SettingsChrome.Layout.showsPromptRowGlyph)
    }

    func testSidebarUsesPlainBackground() {
        XCTAssertFalse(SettingsChrome.Layout.usesTintedSidebarBackground)
    }

    func testTopBarUsesSystemSegmentedControlWithoutAccentFill() {
        XCTAssertFalse(SettingsChrome.Layout.usesAccentToolbarFill)
        XCTAssertTrue(SettingsChrome.Layout.usesSystemSegmentedControl)
    }

    func testBasicLayoutUsesFlatTopBarAndPlainPanes() {
        XCTAssertTrue(SettingsChrome.Layout.usesFlatTopBar)
        XCTAssertFalse(SettingsChrome.Layout.usesPaneCards)
        XCTAssertTrue(SettingsChrome.Layout.usesListRowDividers)
    }

    func testSelectionAccentUsesUnemphasizedSystemSelection() throws {
        let color = try XCTUnwrap(SettingsChrome.Palette.selectionBlue.usingColorSpace(.sRGB))
        let expected = try XCTUnwrap(NSColor.unemphasizedSelectedContentBackgroundColor.usingColorSpace(.sRGB))

        XCTAssertEqual(color.redComponent, expected.redComponent, accuracy: 0.005)
        XCTAssertEqual(color.greenComponent, expected.greenComponent, accuracy: 0.005)
        XCTAssertEqual(color.blueComponent, expected.blueComponent, accuracy: 0.005)
        XCTAssertEqual(color.alphaComponent, expected.alphaComponent, accuracy: 0.001)
    }

    func testToolbarAccentStaysSystemBlue() throws {
        let start = try XCTUnwrap(SettingsChrome.Palette.toolbarBlueStart.usingColorSpace(.sRGB))
        let end = try XCTUnwrap(SettingsChrome.Palette.toolbarBlueEnd.usingColorSpace(.sRGB))

        XCTAssertEqual(start.redComponent, 0.07, accuracy: 0.005)
        XCTAssertEqual(start.greenComponent, 0.39, accuracy: 0.005)
        XCTAssertEqual(start.blueComponent, 0.93, accuracy: 0.005)

        XCTAssertEqual(end.redComponent, 0.07, accuracy: 0.005)
        XCTAssertEqual(end.greenComponent, 0.39, accuracy: 0.005)
        XCTAssertEqual(end.blueComponent, 0.93, accuracy: 0.005)
    }

    func testCanvasUsesPlainWindowBackground() throws {
        let color = try XCTUnwrap(NSColor(SettingsChrome.Palette.background).usingColorSpace(.sRGB))

        XCTAssertGreaterThanOrEqual(color.redComponent, 0.98)
        XCTAssertGreaterThanOrEqual(color.greenComponent, 0.98)
        XCTAssertGreaterThanOrEqual(color.blueComponent, 0.98)
    }
}
