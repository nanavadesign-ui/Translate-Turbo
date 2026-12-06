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

    private let compactSize = CGSize(width: 300, height: 112)

    func testNearSelectionPlacesBelowSelectionWhenRoomExists() {
        let selection = CGRect(x: 340, y: 600, width: 180, height: 22)
        let result = WindowPlacementCalculator.computePlacement(
            placement: .nearSelection,
            panelSize: compactSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 420, y: 610),
            selectionRect: selection,
            edgeMargin: margin
        )

        XCTAssertEqual(result.verticalAnchor, .topFixed)
        XCTAssertEqual(result.origin.x, 340)
        XCTAssertEqual(result.origin.y, selection.minY - 10 - compactSize.height)
    }

    func testNearSelectionFlipsAboveWhenNearBottomEdge() {
        let selection = CGRect(x: 340, y: 55, width: 180, height: 22)
        let result = WindowPlacementCalculator.computePlacement(
            placement: .nearSelection,
            panelSize: compactSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 420, y: 65),
            selectionRect: selection,
            edgeMargin: margin
        )

        XCTAssertEqual(result.verticalAnchor, .bottomFixed)
        XCTAssertEqual(result.origin.x, 340)
        XCTAssertEqual(result.origin.y, selection.maxY + 10)
    }

    func testNearSelectionPlacesBesideTallSelection() {
        let tallSelection = CGRect(x: 240, y: 400, width: 280, height: 220)
        let result = WindowPlacementCalculator.computePlacement(
            placement: .nearSelection,
            panelSize: compactSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 360, y: 500),
            selectionRect: tallSelection,
            edgeMargin: margin
        )

        XCTAssertEqual(result.origin.x, tallSelection.maxX + 10)
        XCTAssertEqual(result.verticalAnchor, .topFixed)
    }

    func testNearSelectionFallsBackToMouseLocationWithoutSelectionRect() {
        let mouse = CGPoint(x: 680, y: 520)
        let result = WindowPlacementCalculator.computePlacement(
            placement: .nearSelection,
            panelSize: compactSize,
            visibleFrame: screenFrame,
            mouseLocation: mouse,
            selectionRect: nil,
            edgeMargin: margin
        )

        XCTAssertLessThan(abs(result.origin.x - mouse.x), 40)
        XCTAssertGreaterThanOrEqual(result.origin.y, screenFrame.minY + margin)
        XCTAssertLessThanOrEqual(result.origin.y + compactSize.height, mouse.y)
    }

    func testTopRightModeDocksAtExpectedEdge() {
        let topRight = WindowPlacementCalculator.computeOrigin(
            placement: .topRight,
            panelSize: panelSize,
            visibleFrame: screenFrame,
            mouseLocation: CGPoint(x: 1000, y: 200),
            edgeMargin: margin
        )
        XCTAssertEqual(topRight.x, screenFrame.maxX - panelSize.width - margin)
        XCTAssertEqual(topRight.y, screenFrame.maxY - panelSize.height - margin)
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
