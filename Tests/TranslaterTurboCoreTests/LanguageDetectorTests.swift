import XCTest
@testable import TranslaterTurboCore

final class LanguageDetectorTests: XCTestCase {
    private let detector = LanguageDetector()

    func testDetectsRussianSentenceAndShortWords() {
        XCTAssertEqual(detector.detectLanguage(for: "Привет"), .russian)
        XCTAssertEqual(detector.detectLanguage(for: "быстро и удобно"), .russian)
        XCTAssertEqual(detector.detectLanguage(for: "Это приложение переводит текст на лету."), .russian)
    }

    func testDetectsGermanTextAndUmlauts() {
        XCTAssertEqual(detector.detectLanguage(for: "Guten Morgen, wie geht es Ihnen?"), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Übersetzung"), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Straße"), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Arbeit"), .german)
        XCTAssertEqual(detector.detectLanguage(for: "Zeit"), .german)
    }

    func testDetectsEnglishText() {
        XCTAssertEqual(detector.detectLanguage(for: "Hello world"), .english)
        XCTAssertEqual(detector.detectLanguage(for: "Fast translation"), .english)
        XCTAssertEqual(detector.detectLanguage(for: "Ultra-fast offline translation for macOS"), .english)
    }

    func testEmptyOrPunctuationReturnsNil() {
        XCTAssertNil(detector.detectLanguage(for: ""))
        XCTAssertNil(detector.detectLanguage(for: "   \n\t  "))
        XCTAssertNil(detector.detectLanguage(for: "123456 — !!"))
    }
}
