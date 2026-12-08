import Foundation
import XCTest
@testable import TranslaterTurboCore

private actor SpyPrewarmEngine: TranslationProviding {
    private(set) var prewarmedPairs: [LanguagePair] = []
    private(set) var prewarmSpeedMode: TranslationSpeedMode?
    private let delayMilliseconds: Int

    init(delayMilliseconds: Int = 10) {
        self.delayMilliseconds = delayMilliseconds
    }

    func translate(
        text: String,
        from source: AppLanguage,
        to target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) async throws -> String {
        if delayMilliseconds > 0 {
            try await Task.sleep(for: .milliseconds(delayMilliseconds))
        }
        return "[\(target.code)] \(text)"
    }

    func availability(from source: AppLanguage, to target: AppLanguage) async -> LanguagePackStatus {
        .installed
    }

    func supportedLanguages() async -> [AppLanguage] {
        [.english, .german, .russian]
    }

    func prewarm(pairs: [LanguagePair], speedMode: TranslationSpeedMode) async {
        prewarmedPairs = pairs
        prewarmSpeedMode = speedMode
    }

    func invalidateSessions() async {}
}

final class PerformanceAndCacheTests: XCTestCase {
    func testDefaultCacheCapacityIs500AndExportImportPreservesLRUOrder() {
        var cache = TranslationCache()
        XCTAssertEqual(cache.capacity, 500)

        let k1 = TranslationCacheKey(text: "one", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        let k2 = TranslationCacheKey(text: "two", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        let k3 = TranslationCacheKey(text: "three", sourceCode: "en", targetCode: "ru", speedMode: .turbo)

        cache.set("один", for: k1)
        cache.set("два", for: k2)
        cache.set("три", for: k3)
        // Touch k1 so order becomes: k2 (oldest), k3, k1 (newest)
        XCTAssertEqual(cache.get(k1), "один")

        let exported = cache.exportEntries()
        XCTAssertEqual(exported.map(\.key), [k2, k3, k1])

        var restored = TranslationCache(capacity: 2)
        restored.importEntries(exported)
        XCTAssertEqual(restored.count, 2)
        XCTAssertNil(restored.get(k2))
        XCTAssertEqual(restored.get(k3), "три")
        XCTAssertEqual(restored.get(k1), "один")
    }

    func testDiskCacheStoreRoundTripsAndFiltersOversizedEntries() {
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("TTCacheTests.\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("cache.json")
        let store = TranslationCacheDiskStore(fileURL: fileURL, maxEntryCharacterCount: 20, debounceMilliseconds: 0)

        let shortKey = TranslationCacheKey(text: "hello", sourceCode: "en", targetCode: "ru", speedMode: .turbo)
        let hugeKey = TranslationCacheKey(text: String(repeating: "a", count: 50), sourceCode: "en", targetCode: "ru", speedMode: .turbo)

        store.flush([
            TranslationCacheEntry(key: shortKey, value: "привет"),
            TranslationCacheEntry(key: hugeKey, value: "слишком длинно")
        ])

        let loaded = store.load()
        XCTAssertEqual(loaded, [TranslationCacheEntry(key: shortKey, value: "привет")])
    }

    @MainActor
    func testBootstrapPrewarmsInstalledPairsAndWaitSettlesOrTimesOut() async throws {
        let suiteName = "PerformanceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        settings.nativeLanguage = .russian
        settings.primaryTargetLanguage = .english
        settings.secondaryTargetLanguage = .german

        let fastEngine = SpyPrewarmEngine(delayMilliseconds: 12)
        let fastVM = TranslatorViewModel(
            engine: fastEngine,
            settings: settings,
            history: TranslationHistoryStore(defaults: defaults, storageKey: "hist-fast")
        )

        await fastVM.bootstrap()
        try await Task.sleep(for: .milliseconds(30))
        let warmed = await fastEngine.prewarmedPairs
        XCTAssertFalse(warmed.isEmpty)
        XCTAssertLessThanOrEqual(warmed.count, 4)

        fastVM.translateCapturedText("hello world")
        await fastVM.waitForCurrentTranslation(timeoutMs: 250)
        XCTAssertEqual(fastVM.primaryTranslation, "[ru] hello world")

        // Verify short timeout returns promptly without cancelling the underlying translation task.
        let slowEngine = SpyPrewarmEngine(delayMilliseconds: 180)
        let slowVM = TranslatorViewModel(
            engine: slowEngine,
            settings: settings,
            history: TranslationHistoryStore(defaults: defaults, storageKey: "hist-slow")
        )
        slowVM.translateCapturedText("slow text")
        await slowVM.waitForCurrentTranslation(timeoutMs: 15)
        XCTAssertEqual(slowVM.primaryTranslation, "")
        await slowVM.waitForCurrentTranslation(timeoutMs: 400)
        XCTAssertEqual(slowVM.primaryTranslation, "[ru] slow text")
    }

    @MainActor
    func testHistoryStoreFlushWritesImmediately() throws {
        let suiteName = "HistoryFlushTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = TranslationHistoryStore(defaults: defaults, storageKey: "history")
        store.add(
            sourceText: "Good morning",
            sourceLanguage: .english,
            primaryTarget: .russian,
            primaryTranslation: "Доброе утро"
        )
        store.flush()

        let reloaded = TranslationHistoryStore(defaults: defaults, storageKey: "history")
        XCTAssertEqual(reloaded.items.count, 1)
        XCTAssertEqual(reloaded.items.first?.primaryTranslation, "Доброе утро")
    }
}
