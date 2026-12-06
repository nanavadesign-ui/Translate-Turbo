import XCTest
@testable import TranslaterTurboCore

final class TranslationCacheTests: XCTestCase {
    func testStoresAndRetrievesByLanguageAndSpeed() {
        var cache = TranslationCache(capacity: 10)
        let deKey = TranslationCacheKey(text: "Привет", sourceCode: "ru", targetCode: "de", speedMode: .turbo)
        let enKey = TranslationCacheKey(text: "Привет", sourceCode: "ru", targetCode: "en", speedMode: .turbo)
        let accurateKey = TranslationCacheKey(text: "Привет", sourceCode: "ru", targetCode: "de", speedMode: .accurate)

        cache.set("Hallo", for: deKey)
        cache.set("Hello", for: enKey)
        cache.set("Guten Tag", for: accurateKey)

        XCTAssertEqual(cache.get(deKey), "Hallo")
        XCTAssertEqual(cache.get(enKey), "Hello")
        XCTAssertEqual(cache.get(accurateKey), "Guten Tag")
        XCTAssertEqual(cache.count, 3)
    }

    func testLRUEvictionRemovesLeastRecentlyUsedItem() {
        var cache = TranslationCache(capacity: 2)
        let k1 = TranslationCacheKey(text: "one", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        let k2 = TranslationCacheKey(text: "two", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        let k3 = TranslationCacheKey(text: "three", sourceCode: "en", targetCode: "ru", speedMode: .turbo)

        cache.set("один", for: k1)
        cache.set("два", for: k2)
        // Touch k1 so k2 becomes least recently used
        XCTAssertEqual(cache.get(k1), "один")

        cache.set("три", for: k3)

        XCTAssertEqual(cache.count, 2)
        XCTAssertEqual(cache.get(k1), "один")
        XCTAssertNil(cache.get(k2))
        XCTAssertEqual(cache.get(k3), "три")
    }

    func testClearEmptiesCache() {
        var cache = TranslationCache(capacity: 5)
        let key = TranslationCacheKey(text: "test", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        cache.set("тест", for: key)
        cache.clear()

        XCTAssertEqual(cache.count, 0)
        XCTAssertNil(cache.get(key))
    }
}
