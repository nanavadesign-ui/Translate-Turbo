import XCTest
@testable import TranslaterTurboCore

final class LanguageRouterTests: XCTestCase {
    private let router = LanguageRouter()
    private let ruDeEnProfile = LanguageProfile(native: .russian, primaryTarget: .german, secondaryTarget: .english)
    private let enEsFrProfile = LanguageProfile(native: .english, primaryTarget: .spanish, secondaryTarget: .french)
    private let twoLangProfile = LanguageProfile(native: .english, primaryTarget: .german, secondaryTarget: nil)

    func testForeignLanguageRoutesToNativeByDefault() {
        let decision = router.route(
            detectedSource: .german,
            textLength: 40,
            profile: ruDeEnProfile,
            autoDualForShortNative: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .german, primaryTarget: .russian, secondaryTarget: nil))
        XCTAssertFalse(decision.isDualMode)
    }

    func testCustomProfileRoutesSpanishToEnglish() {
        let decision = router.route(
            detectedSource: .spanish,
            textLength: 45,
            profile: enEsFrProfile,
            autoDualForShortNative: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .spanish, primaryTarget: .english, secondaryTarget: nil))
    }

    func testShortNativeTextAutoRoutesToDualTargetsWhenConfigured() {
        let decision = router.route(
            detectedSource: .english,
            textLength: 32,
            profile: enEsFrProfile,
            autoDualForShortNative: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .english, primaryTarget: .spanish, secondaryTarget: .french))
        XCTAssertTrue(decision.isDualMode)
    }

    func testTwoLanguageProfileStaysSingleModeForShortText() {
        let decision = router.route(
            detectedSource: .english,
            textLength: 18,
            profile: twoLangProfile,
            autoDualForShortNative: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .english, primaryTarget: .german, secondaryTarget: nil))
        XCTAssertFalse(decision.isDualMode)
    }

    func testLongNativeTextRoutesToSinglePrimaryTarget() {
        let decision = router.route(
            detectedSource: .russian,
            textLength: 260,
            profile: ruDeEnProfile,
            autoDualForShortNative: true,
            shortTextThreshold: 120
        )

        XCTAssertEqual(decision, RouteDecision(source: .russian, primaryTarget: .german, secondaryTarget: nil))
        XCTAssertFalse(decision.isDualMode)
    }

    func testQuickTargetCyclingRespectsProfile() {
        XCTAssertEqual(
            router.nextQuickTarget(currentSource: .russian, currentTarget: .german, profile: ruDeEnProfile),
            .english
        )
        XCTAssertEqual(
            router.nextQuickTarget(currentSource: .russian, currentTarget: .english, profile: ruDeEnProfile),
            .german
        )
        XCTAssertEqual(
            router.nextQuickTarget(currentSource: .english, currentTarget: .spanish, profile: enEsFrProfile),
            .french
        )
        XCTAssertEqual(
            router.nextQuickTarget(currentSource: .german, currentTarget: .russian, profile: ruDeEnProfile),
            .english
        )
    }
}
