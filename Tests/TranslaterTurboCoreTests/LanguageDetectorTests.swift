import XCTest
@testable import TranslaterTurboCore

final class LanguageDetectorTests: XCTestCase {
    private let detector = LanguageDetector()

    func testDetectsRussianSentenceAndShortWordsWithProfileHints() {
        let hints: [AppLanguage] = [.russian, .german, .english]
        XCTAssertEqual(detector.detectLanguage(for: "Привет", preferredLanguages: hints), .russian)
        XCTAssertEqual(detector.detectLanguage(for: "быстро и удобно", preferredLanguages: hints), .russian)
        XCTAssertEqual(detector.detectLanguage(for: "Это приложение переводит текст на лету.", preferredLanguages: hints), .russian)
    }

    func testDetectsGermanTextAndUmlauts() {
        let hints: [AppLanguage] = [.english, .german]
        XCTAssertEqual(detector.detectLanguage(for: "Guten Morgen, wie geht es Ihnen?", preferredLanguages: hints), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Übersetzung", preferredLanguages: hints), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Straße", preferredLanguages: hints), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Arbeit", preferredLanguages: hints), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Zeit", preferredLanguages: hints), .german)
    }

    func testDetectsEnglishAndSpanishWithCustomProfile() {
        let hints: [AppLanguage] = [.english, .spanish, .french]
        XCTAssertEqual(detector.detectLanguage(for: "Hello world", preferredLanguages: hints), .english)
        XCTAssertEqual(detector.detectLanguage(for: "Fast translation", preferredLanguages: hints), .english)
        XCTAssertEqual(detector.detectLanguage(for: "Buenos días, ¿cómo estás?", preferredLanguages: hints), .spanish)
        XCTAssertEqual(detector.detectLanguage(for: "Bonjour tout le monde", preferredLanguages: hints), .french)
    }

    func testEmptyOrPunctuationReturnsNil() {
        XCTAssertNil(detector.detectLanguage(for: ""))
        XCTAssertNil(detector.detectLanguage(for: "   \n\t  "))
        XCTAssertNil(detector.detectLanguage(for: "123456 — !!"))
    }
}
