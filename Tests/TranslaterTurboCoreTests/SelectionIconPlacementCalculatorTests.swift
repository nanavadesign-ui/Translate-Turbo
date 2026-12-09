import CoreGraphics
import XCTest
@testable import TranslaterTurboCore

final class SelectionIconPlacementCalculatorTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let icon = CGSize(width: 40, height: 40)

    private func frame(for origin: CGPoint) -> CGRect {
        CGRect(origin: origin, size: icon)
    }

    func testIconSitsRightOfPointerAndBelowTheLine() {
        let anchor = CGPoint(x: 600, y: 500)
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: anchor,
            selectionRect: CGRect(x: 400, y: 490, width: 200, height: 20),
            iconSize: icon,
            visibleFrame: screen
        )

        XCTAssertGreaterThan(origin.x, anchor.x)
        XCTAssertLessThan(frame(for: origin).maxY, 490, "Icon must not cover the selected line")
    }

    func testIconNeverOverlapsSingleLineSelection() {
        let selection = CGRect(x: 400, y: 490, width: 200, height: 20)
        // Dragged right-to-left: the pointer ends at the left edge of the selection.
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: CGPoint(x: 400, y: 500),
            selectionRect: selection,
            iconSize: icon,
            visibleFrame: screen
        )
        XCTAssertFalse(frame(for: origin).intersects(selection))
    }

    func testUpwardMultiLineDragPutsIconAboveSelection() {
        let selection = CGRect(x: 300, y: 400, width: 500, height: 80)
        // Pointer finished near the top line.
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: CGPoint(x: 320, y: 470),
            selectionRect: selection,
            iconSize: icon,
            visibleFrame: screen
        )
        XCTAssertGreaterThanOrEqual(origin.y, selection.maxY)
    }

    func testDownwardMultiLineDragPutsIconBelowSelection() {
        let selection = CGRect(x: 300, y: 400, width: 500, height: 80)
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: CGPoint(x: 780, y: 410),
            selectionRect: selection,
            iconSize: icon,
            visibleFrame: screen
        )
        XCTAssertLessThanOrEqual(frame(for: origin).maxY, selection.minY)
    }

    func testFlipsToLeftNearRightScreenEdge() {
        let anchor = CGPoint(x: 1430, y: 500)
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: anchor,
            selectionRect: nil,
            iconSize: icon,
            visibleFrame: screen
        )
        XCTAssertLessThan(origin.x, anchor.x)
        XCTAssertLessThanOrEqual(frame(for: origin).maxX, screen.maxX)
    }

    func testFlipsAboveNearBottomScreenEdge() {
        let anchor = CGPoint(x: 600, y: 24)
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: anchor,
            selectionRect: nil,
            iconSize: icon,
            visibleFrame: screen
        )
        XCTAssertGreaterThan(origin.y, anchor.y)
    }

    func testResultAlwaysStaysInsideVisibleFrame() {
        let anchors = [
            CGPoint(x: 0, y: 0),
            CGPoint(x: 1440, y: 900),
            CGPoint(x: 1440, y: 0),
            CGPoint(x: 0, y: 900),
            CGPoint(x: 720, y: 450)
        ]
        for anchor in anchors {
            let origin = SelectionIconPlacementCalculator.origin(
                anchor: anchor,
                selectionRect: nil,
                iconSize: icon,
                visibleFrame: screen
            )
            XCTAssertTrue(screen.contains(frame(for: origin)), "Icon left the screen for anchor \(anchor)")
        }
    }

    func testRespectsVisibleFrameOffset() {
        // Secondary display placed to the right and above the primary.
        let secondary = CGRect(x: 1440, y: 200, width: 1920, height: 1080)
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: CGPoint(x: 1500, y: 300),
            selectionRect: nil,
            iconSize: icon,
            visibleFrame: secondary
        )
        XCTAssertTrue(secondary.contains(frame(for: origin)))
    }
}
