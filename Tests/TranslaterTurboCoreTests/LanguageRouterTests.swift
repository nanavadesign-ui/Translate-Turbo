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

@MainActor
final class LanguageMenuDeduplicationTests: XCTestCase {
    func testCanonicalCollapsesRegionalVariantsAndChineseScripts() {
        XCTAssertEqual(AppLanguage(code: "ar-AE").canonical, AppLanguage(code: "ar"))
        XCTAssertEqual(AppLanguage(code: "en-GB").canonical, .english)
        XCTAssertEqual(AppLanguage(code: "zh").canonical.code, "zh-Hans")
        XCTAssertEqual(AppLanguage(code: "zh-CN").canonical.code, "zh-Hans")
        XCTAssertEqual(AppLanguage(code: "zh-TW").canonical.code, "zh-Hant")
        XCTAssertEqual(AppLanguage(code: "zh-HK").canonical.code, "zh-Hant")
        XCTAssertEqual(AppLanguage(code: "zh-Hant").canonical.code, "zh-Hant")
    }

    func testMergedLanguageListHasEachLanguageOnce() {
        let engine = ["ar-AE", "ar-SA", "zh", "zh-HK", "zh-TW", "en", "en-GB", "en-US", "pt", "pt-PT", "da", "he"]
            .map { AppLanguage(code: $0) }
        let merged = TranslatorViewModel.mergeLanguages(engineLanguages: engine, prioritizing: [.russian, .english])

        let names = merged.map(\.displayName)
        XCTAssertEqual(names.count, Set(names).count, "Duplicate menu entries: \(names)")
        XCTAssertEqual(merged.prefix(2).map(\.code), ["ru", "en"])
        XCTAssertTrue(merged.contains { $0.code == "zh-Hans" })
        XCTAssertTrue(merged.contains { $0.code == "zh-Hant" })
        XCTAssertTrue(merged.contains { $0.code == "da" })
        XCTAssertFalse(merged.contains { $0.code == "zh" || $0.code == "ar-AE" })
    }
}

final class ChineseLanguageCodeTests: XCTestCase {
    func testStoredLegacyChineseCodesDecodeToScripts() throws {
        let json = Data(#"[{"code":"zh"},{"code":"zh-TW"},{"code":"zh-Hant"}]"#.utf8)
        let decoded = try JSONDecoder().decode([AppLanguage].self, from: json)
        XCTAssertEqual(decoded.map(\.code), ["zh-Hans", "zh-Hant", "zh-Hant"])
        XCTAssertEqual(decoded[0].displayName, "Chinese (Simplified)")
        XCTAssertEqual(decoded[1].displayName, "Chinese (Traditional)")
    }
}
