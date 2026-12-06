import CoreGraphics
import XCTest
@testable import TranslaterTurboCore

final class CompactCardSizingCalculatorTests: XCTestCase {
    private let screenFrame = CGRect(x: 0, y: 0, width: 1440, height: 875)

    func testShortTwoWordTranslationStaysReadableAboveMinimumFloor() {
        let width = CompactCardSizingCalculator.preferredWidth(
            singleLineWidth: 96,
            textLength: 14,
            containsNewline: false,
            isDualMode: false,
            visibleFrame: screenFrame
        )
        let height = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 42,
            isDualMode: false,
            hasBanner: false,
            visibleFrame: screenFrame
        )

        XCTAssertGreaterThanOrEqual(width, CompactCardSizingCalculator.singleMinWidth)
        XCTAssertEqual(width, 236)
        XCTAssertGreaterThanOrEqual(height, CompactCardSizingCalculator.singleMinHeight)
        XCTAssertEqual(height, 92)
    }

    func testMediumSentenceWidensComfortablyUpTo430AndFitsWithoutClipping() {
        let width = CompactCardSizingCalculator.preferredWidth(
            singleLineWidth: 365,
            textLength: 58,
            containsNewline: false,
            isDualMode: false,
            visibleFrame: screenFrame
        )
        let height = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 68,
            isDualMode: false,
            hasBanner: false,
            visibleFrame: screenFrame
        )

        XCTAssertEqual(width, 405)
        XCTAssertEqual(height, 104)
    }

    func testLongParagraphWidensUpTo560AndGrowsTallToShowText() {
        let width = CompactCardSizingCalculator.preferredWidth(
            singleLineWidth: 1800,
            textLength: 600,
            containsNewline: true,
            isDualMode: false,
            visibleFrame: screenFrame
        )
        let height = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 360,
            isDualMode: false,
            hasBanner: false,
            visibleFrame: screenFrame
        )

        XCTAssertEqual(width, 560)
        XCTAssertEqual(height, 396)
    }

    func testHugeTextClampsToMaxHeightCap() {
        let maxAllowed = CompactCardSizingCalculator.maxHeight(isDualMode: false, visibleFrame: screenFrame)
        let height = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 2400,
            isDualMode: false,
            hasBanner: false,
            visibleFrame: screenFrame
        )

        XCTAssertLessThanOrEqual(maxAllowed, screenFrame.height * 0.65)
        XCTAssertEqual(height, maxAllowed)
    }

    func testDualModeAndBannerAddExpectedHeightAndMinimums() {
        let width = CompactCardSizingCalculator.preferredWidth(
            singleLineWidth: 120,
            textLength: 24,
            containsNewline: false,
            isDualMode: true,
            visibleFrame: screenFrame
        )
        let baseHeight = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 140,
            isDualMode: true,
            hasBanner: false,
            visibleFrame: screenFrame
        )
        let withBannerHeight = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: 140,
            isDualMode: true,
            hasBanner: true,
            visibleFrame: screenFrame
        )

        XCTAssertEqual(width, CompactCardSizingCalculator.dualMinWidth)
        XCTAssertEqual(withBannerHeight - baseHeight, CompactCardSizingCalculator.bannerHeight)
    }
}
