import CoreGraphics
import XCTest
@testable import TranslaterTurboCore

final class WindowPlacementCalculatorTests: XCTestCase {
    private let screenFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let panelSize = CGSize(width: 436, height: 456)
    private let margin: CGFloat = 20

    func testSmartSidePlacesOnRightWhenCursorIsOnLeftHalf() {
        let origin = WindowPlacementCalculator.computeOrigin(
            placement: .smartSide,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 320, y: 500),
            edgeMargin: margin
        )

        XCTAssertEqual(origin.x, screenFrame.maxX - panelSize.width - margin)
        XCTAssertGreaterThanOrEqual(origin.y, screenFrame.minY + margin)
        XCTAssertLessThanOrEqual(origin.y, screenFrame.maxY - panelSize.height - margin)
    }

    func testSmartSidePlacesOnLeftWhenCursorIsOnRightHalf() {
        let origin = WindowPlacementCalculator.computeOrigin(
            placement: .smartSide,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 1120, y: 450),
            edgeMargin: margin
        )

        XCTAssertEqual(origin.x, screenFrame.minX + margin)
    }

    func testTopRightAndTopLeftModesDockAtExpectedEdges() {
        let topRight = WindowPlacementCalculator.computeOrigin(
            placement: .topRight,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 1000, y: 200),
            edgeMargin: margin
        )
        XCTAssertEqual(topRight.x, screenFrame.maxX - panelSize.width - margin)
        XCTAssertEqual(topRight.y, screenFrame.maxY - panelSize.height - margin)

        let topLeft = WindowPlacementCalculator.computeOrigin(
            placement: .topLeft,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 200, y: 200),
            edgeMargin: margin
        )
        XCTAssertEqual(topLeft.x, screenFrame.minX + margin)
        XCTAssertEqual(topLeft.y, screenFrame.maxY - panelSize.height - margin)
    }

    func testCenterModeAndClampingStayInsideVisibleFrame() {
        let centered = WindowPlacementCalculator.computeOrigin(
            placement: .center,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 700, y: 500),
            edgeMargin: margin
        )
        XCTAssertEqual(centered.x, round(screenFrame.midX - panelSize.width * 0.5))

        let clampedLow = WindowPlacementCalculator.computeOrigin(
            placement: .smartSide,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 100, y: -500),
            edgeMargin: margin
        )
        XCTAssertEqual(clampedLow.y, screenFrame.minY + margin)
    }
}
