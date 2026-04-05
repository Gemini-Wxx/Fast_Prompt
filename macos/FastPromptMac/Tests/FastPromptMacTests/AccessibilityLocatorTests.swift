import CoreGraphics
import XCTest
@testable import FastPromptMac

final class AccessibilityLocatorTests: XCTestCase {
    func testConvertAXRectToCocoaCoordinatesFlipsYAxisWithinScreen() {
        let screenFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let axRect = CGRect(x: 240, y: 120, width: 420, height: 32)

        let converted = cocoaRectFromAXRect(axRect, in: screenFrame)

        XCTAssertEqual(converted.origin.x, 240, accuracy: 0.001)
        XCTAssertEqual(converted.origin.y, 748, accuracy: 0.001)
        XCTAssertEqual(converted.width, 420, accuracy: 0.001)
        XCTAssertEqual(converted.height, 32, accuracy: 0.001)
    }

    func testConvertAXRectToCocoaCoordinatesSupportsOffsetScreenFrames() {
        let screenFrame = CGRect(x: 1512, y: 0, width: 1728, height: 1117)
        let axRect = CGRect(x: 1780, y: 180, width: 520, height: 28)

        let converted = cocoaRectFromAXRect(axRect, in: screenFrame)

        XCTAssertEqual(converted.origin.x, 1780, accuracy: 0.001)
        XCTAssertEqual(converted.origin.y, 909, accuracy: 0.001)
    }

    func testCenteredRectStaysCenteredInsideWindowBounds() {
        let windowRect = CGRect(x: 240, y: 120, width: 1200, height: 800)
        let panelSize = CGSize(width: 520, height: 320)

        let centered = centeredRect(in: windowRect, panelSize: panelSize)

        XCTAssertEqual(centered.origin.x, 580, accuracy: 0.001)
        XCTAssertEqual(centered.origin.y, 360, accuracy: 0.001)
    }

    func testCenteredRectClampsWithinVisibleScreenBounds() {
        let windowRect = CGRect(x: 3000, y: 900, width: 640, height: 320)
        let panelSize = CGSize(width: 760, height: 420)
        let screenFrame = CGRect(x: 1512, y: 0, width: 1728, height: 1117)

        let centered = centeredRect(in: windowRect, panelSize: panelSize, screenFrame: screenFrame)

        XCTAssertGreaterThanOrEqual(centered.minX, screenFrame.minX + 8)
        XCTAssertLessThanOrEqual(centered.maxX, screenFrame.maxX - 8)
        XCTAssertGreaterThanOrEqual(centered.minY, screenFrame.minY + 8)
        XCTAssertLessThanOrEqual(centered.maxY, screenFrame.maxY - 8)
    }
}
