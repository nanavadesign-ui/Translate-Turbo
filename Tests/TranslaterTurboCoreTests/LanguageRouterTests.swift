import XCTest
@testable import TranslaterTurboCore

final class LanguageRouterTests: XCTestCase {
    private let router = LanguageRouter()

    func testGermanAlwaysRoutesToRussianByDefault() {
        let decision = router.route(
            detectedSource: .german,
            textLength: 40,
            preferredRussianTarget: .german,
            autoDualForShortRussian: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .german, primaryTarget: .russian, secondaryTarget: nil))
        XCTAssertFalse(decision.isDualMode)
    }

    func testEnglishAlwaysRoutesToRussianByDefault() {
        let decision = router.route(
            detectedSource: .english,
            textLength: 35,
            preferredRussianTarget: .english,
            autoDualForShortRussian: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .english, primaryTarget: .russian, secondaryTarget: nil))
    }

    func testShortRussianAutoRoutesToDualGermanAndEnglish() {
        let decision = router.route(
            detectedSource: .russian,
            textLength: 45,
            preferredRussianTarget: .german,
            autoDualForShortRussian: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .russian, primaryTarget: .german, secondaryTarget: .english))
        XCTAssertTrue(decision.isDualMode)
    }

    func testLongRussianRoutesToSinglePreferredTarget() {
        let decision = router.route(
            detectedSource: .russian,
            textLength: 260,
            preferredRussianTarget: .english,
            autoDualForShortRussian: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .russian, primaryTarget: .english, secondaryTarget: nil))
        XCTAssertFalse(decision.isDualMode)
    }

    func testDisabledAutoDualUsesSinglePreferredTarget() {
        let decision = router.route(
            detectedSource: .russian,
            textLength: 12,
            preferredRussianTarget: .german,
            autoDualForShortRussian: false,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .russian, primaryTarget: .german, secondaryTarget: nil))
    }

    func testQuickTargetCycling() {
        XCTAssertEqual(router.nextQuickTarget(currentSource: .russian, currentTarget: .german), .english)
        XCTAssertEqual(router.nextQuickTarget(currentSource: .russian, currentTarget: .english), .german)
        XCTAssertEqual(router.nextQuickTarget(currentSource: .german, currentTarget: .russian), .english)
        XCTAssertEqual(router.nextQuickTarget(currentSource: .english, currentTarget: .russian), .german)
    }
}
