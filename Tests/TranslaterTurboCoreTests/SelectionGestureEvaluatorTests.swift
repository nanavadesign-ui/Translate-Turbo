import CoreGraphics
import XCTest
@testable import TranslaterTurboCore

final class SelectionGestureEvaluatorTests: XCTestCase {
    func testPlainClickIsNotASelectionGesture() {
        XCTAssertFalse(SelectionGestureEvaluator.isSelectionGesture(clickCount: 1, dragDistance: 0, shiftHeld: false))
        XCTAssertFalse(SelectionGestureEvaluator.isSelectionGesture(clickCount: 1, dragDistance: 3, shiftHeld: false))
    }

    func testDoubleAndTripleClickAreSelectionGestures() {
        XCTAssertTrue(SelectionGestureEvaluator.isSelectionGesture(clickCount: 2, dragDistance: 0, shiftHeld: false))
        XCTAssertTrue(SelectionGestureEvaluator.isSelectionGesture(clickCount: 3, dragDistance: 0, shiftHeld: false))
    }

    func testDragBeyondThresholdIsASelectionGesture() {
        XCTAssertTrue(SelectionGestureEvaluator.isSelectionGesture(clickCount: 1, dragDistance: 6, shiftHeld: false))
        XCTAssertTrue(SelectionGestureEvaluator.isSelectionGesture(clickCount: 1, dragDistance: 240, shiftHeld: false))
    }

    func testShiftClickExtendsSelection() {
        XCTAssertTrue(SelectionGestureEvaluator.isSelectionGesture(clickCount: 1, dragDistance: 0, shiftHeld: true))
    }

    func testDragDistanceIsEuclidean() {
        let distance = SelectionGestureEvaluator.dragDistance(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 3, y: 4))
        XCTAssertEqual(distance, 5, accuracy: 0.0001)
    }

    func testMeaningfulTextNeedsLetterOrDigit() {
        XCTAssertTrue(SelectionGestureEvaluator.isMeaningfulText("Hello"))
        XCTAssertTrue(SelectionGestureEvaluator.isMeaningfulText("  Привет  "))
        XCTAssertTrue(SelectionGestureEvaluator.isMeaningfulText("42"))
        XCTAssertTrue(SelectionGestureEvaluator.isMeaningfulText("翻訳"))
        XCTAssertFalse(SelectionGestureEvaluator.isMeaningfulText(""))
        XCTAssertFalse(SelectionGestureEvaluator.isMeaningfulText(" \n\t "))
        XCTAssertFalse(SelectionGestureEvaluator.isMeaningfulText("…—,.;"))
    }

    func testSelectionWithoutBoundsIsAccepted() {
        XCTAssertTrue(
            SelectionGestureEvaluator.isSelectionNearGesture(
                selectionRect: nil,
                mouseDown: CGPoint(x: 10, y: 10),
                mouseUp: CGPoint(x: 900, y: 700)
            )
        )
    }

    func testSelectionNearMouseUpIsAccepted() {
        let selection = CGRect(x: 300, y: 500, width: 200, height: 20)
        XCTAssertTrue(
            SelectionGestureEvaluator.isSelectionNearGesture(
                selectionRect: selection,
                mouseDown: CGPoint(x: 1000, y: 100),
                mouseUp: CGPoint(x: 510, y: 510)
            )
        )
    }

    func testSelectionNearMouseDownIsAccepted() {
        // Drag that ended in empty space far right of a line still started on the text.
        let selection = CGRect(x: 300, y: 500, width: 200, height: 20)
        XCTAssertTrue(
            SelectionGestureEvaluator.isSelectionNearGesture(
                selectionRect: selection,
                mouseDown: CGPoint(x: 310, y: 510),
                mouseUp: CGPoint(x: 1200, y: 510)
            )
        )
    }

    func testStaleSelectionFarFromGestureIsRejected() {
        // Title-bar window drag while some older text selection exists elsewhere in the window.
        let selection = CGRect(x: 300, y: 500, width: 200, height: 20)
        XCTAssertFalse(
            SelectionGestureEvaluator.isSelectionNearGesture(
                selectionRect: selection,
                mouseDown: CGPoint(x: 600, y: 880),
                mouseUp: CGPoint(x: 900, y: 860)
            )
        )
    }
}
