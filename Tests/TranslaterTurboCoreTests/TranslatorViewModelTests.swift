import XCTest
@testable import TranslaterTurboCore

actor MockTranslationEngine: TranslationProviding {
    struct Call: Equatable, Sendable {
        let text: String
        let source: String
        let target: String
    }

    var responses: [String: String] = [:]
    var missingPairs: Set<LanguagePair> = []
    var delayMs: Int = 0
    private(set) var calls: [Call] = []

    func setResponse(_ value: String, text: String, from: AppLanguage, to: AppLanguage) {
        responses["\(from.code)->\(to.code):\(text)"] = value
    }

    func markMissing(from: AppLanguage, to: AppLanguage) {
        missingPairs.insert(LanguagePair(source: from, target: to))
    }

    func setDelayMs(_ ms: Int) {
        delayMs = ms
    }

    func translate(
        text: String,
        from source: AppLanguage,
        to target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) async throws -> String {
        calls.append(Call(text: text, source: source.code, target: target.code))
        if delayMs > 0 {
            try await Task.sleep(for: .milliseconds(delayMs))
        }
        let pair = LanguagePair(source: source, target: target)
        if missingPairs.contains(pair) {
            throw TurboTranslationError.packNotInstalled(source: source, target: target)
        }
        return responses["\(source.code)->\(target.code):\(text)"] ?? "[\(target.code)] \(text)"
    }

    func availability(from source: AppLanguage, to target: AppLanguage) async -> LanguagePackStatus {
        missingPairs.contains(LanguagePair(source: source, target: target)) ? .needsDownload : .installed
    }

    func supportedLanguages() async -> [AppLanguage] {
        AppLanguage.popularLanguages
    }

    func invalidateSessions() async {}
}

@MainActor
final class TranslatorViewModelTests: XCTestCase {
    private func makeIsolatedContext(
        native: AppLanguage = .russian,
        primary: AppLanguage = .german,
        secondary: AppLanguage? = .english
    ) -> (
        viewModel: TranslatorViewModel,
        engine: MockTranslationEngine,
        suiteName: String
    ) {
        let suiteName = "TranslaterTurboTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let settings = AppSettings(defaults: defaults)
        settings.nativeLanguage = native
        settings.primaryTargetLanguage = primary
        settings.secondaryTargetLanguage = secondary
        let history = TranslationHistoryStore(defaults: defaults, storageKey: "history")
        let engine = MockTranslationEngine()
        let vm = TranslatorViewModel(
            engine: engine,
            detector: LanguageDetector(),
            router: LanguageRouter(),
            settings: settings,
            history: history,
            notes: WordNotesStore(
                fileURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(suiteName)-notes.json")
            )
        )
        return (vm, engine, suiteName)
    }

    private func waitUntil(
        timeoutNs: UInt64 = 2_000_000_000,
        condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = DispatchTime.now().uptimeNanoseconds + timeoutNs
        while !condition() {
            if DispatchTime.now().uptimeNanoseconds > deadline {
                XCTFail("Timed out waiting for condition")
                return
            }
            try await Task.sleep(for: .milliseconds(15))
        }
    }

    func testToggleSaveToNotesSavesAndRemovesCurrentTranslation() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setResponse("Доброе утро", text: "Guten Morgen", from: .german, to: .russian)
        XCTAssertFalse(vm.canSaveCurrentToNotes)

        vm.translateCapturedText("Guten Morgen")
        try await waitUntil { vm.primaryTranslation == "Доброе утро" && !vm.isTranslating }

        XCTAssertTrue(vm.canSaveCurrentToNotes)
        XCTAssertFalse(vm.isCurrentSavedToNotes)

        vm.toggleSaveCurrentToNotes()
        XCTAssertTrue(vm.isCurrentSavedToNotes)
        XCTAssertEqual(vm.notes.notes.map(\.translation), ["Доброе утро"])
        XCTAssertEqual(vm.notes.notes.first?.pair, LanguagePair(source: .german, target: .russian))

        vm.toggleSaveCurrentToNotes()
        XCTAssertFalse(vm.isCurrentSavedToNotes)
        XCTAssertTrue(vm.notes.notes.isEmpty)
    }

    func testCapturedGermanTranslatesToNativeAndCachesRepeat() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setResponse("Доброе утро", text: "Guten Morgen", from: .german, to: .russian)

        vm.translateCapturedText("Guten Morgen")
        try await waitUntil { vm.primaryTranslation == "Доброе утро" }

        XCTAssertEqual(vm.sourceLanguage, .german)
        XCTAssertEqual(vm.primaryTarget, .russian)
        XCTAssertFalse(vm.isDualMode)
        XCTAssertFalse(vm.wasCacheHit)
        XCTAssertEqual(vm.history.items.count, 1)

        vm.translateCapturedText("Guten Morgen")
        XCTAssertEqual(vm.primaryTranslation, "Доброе утро")
        XCTAssertTrue(vm.wasCacheHit)
        XCTAssertEqual(vm.lastLatencyMs, 0)

        let recordedCalls = await engine.calls
        XCTAssertEqual(recordedCalls.count, 1)
    }

    func testCustomEnglishSpanishProfileRoutesBidirectionally() async throws {
        let (vm, engine, suite) = makeIsolatedContext(
            native: .english,
            primary: .spanish,
            secondary: nil
        )
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setResponse("Buenos días", text: "Good morning", from: .english, to: .spanish)
        await engine.setResponse("Thank you", text: "Muchas gracias", from: .spanish, to: .english)

        vm.translateCapturedText("Good morning")
        try await waitUntil { vm.primaryTranslation == "Buenos días" }
        XCTAssertFalse(vm.isDualMode)
        XCTAssertEqual(vm.primaryTarget, .spanish)

        vm.translateCapturedText("Muchas gracias")
        try await waitUntil { vm.primaryTranslation == "Thank you" }
        XCTAssertEqual(vm.sourceLanguage, .spanish)
        XCTAssertEqual(vm.primaryTarget, .english)
    }

    func testCapturedShortRussianShowsDualGermanAndEnglish() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setResponse("Hallo Welt", text: "Привет мир", from: .russian, to: .german)
        await engine.setResponse("Hello world", text: "Привет мир", from: .russian, to: .english)

        vm.translateCapturedText("Привет мир")
        try await waitUntil {
            vm.primaryTranslation == "Hallo Welt" && vm.secondaryTranslation == "Hello world"
        }

        XCTAssertEqual(vm.sourceLanguage, .russian)
        XCTAssertTrue(vm.isDualMode)
        XCTAssertEqual(vm.primaryTarget, .german)
        XCTAssertEqual(vm.secondaryTarget, .english)

        vm.cycleQuickTarget()
        try await waitUntil { !vm.isDualMode && vm.primaryTarget == .english }
        XCTAssertEqual(vm.primaryTranslation, "Hello world")
        XCTAssertTrue(vm.wasCacheHit)
    }

    func testSwapLanguagesReversesDirectionAndText() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setResponse("Быстрый перевод", text: "Fast translation", from: .english, to: .russian)
        await engine.setResponse("Fast translation", text: "Быстрый перевод", from: .russian, to: .english)

        vm.translateCapturedText("Fast translation")
        try await waitUntil { vm.primaryTranslation == "Быстрый перевод" }

        vm.swapLanguages()
        XCTAssertEqual(vm.sourceLanguage, .russian)
        XCTAssertEqual(vm.primaryTarget, .english)
        XCTAssertEqual(vm.sourceText, "Быстрый перевод")

        try await waitUntil { vm.primaryTranslation == "Fast translation" }
    }

    func testMissingPackSetsMissingPackPairWithoutCrashing() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.markMissing(from: .german, to: .russian)

        vm.translateCapturedText("Guten Tag")
        try await waitUntil { vm.missingPackPair != nil }

        XCTAssertEqual(vm.missingPackPair, LanguagePair(source: .german, target: .russian))
        XCTAssertEqual(vm.primaryTranslation, "")
    }

    func testToggleDualModeSwitchesBetweenSingleAndDual() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        let longRussian = String(repeating: "Очень длинный текст для проверки переключения режимов. ", count: 4)
        await engine.setResponse("Langer Text", text: longRussian.trimmingCharacters(in: .whitespacesAndNewlines), from: .russian, to: .german)
        await engine.setResponse("Long text", text: longRussian.trimmingCharacters(in: .whitespacesAndNewlines), from: .russian, to: .english)

        vm.translateCapturedText(longRussian)
        try await waitUntil { vm.primaryTranslation == "Langer Text" }
        XCTAssertFalse(vm.isDualMode)

        vm.toggleDualMode()
        try await waitUntil { vm.isDualMode && vm.secondaryTranslation == "Long text" }
        XCTAssertEqual(vm.primaryTranslation, "Langer Text")

        vm.toggleDualMode()
        try await waitUntil { !vm.isDualMode }
        XCTAssertEqual(vm.secondaryTranslation, "")
    }

    func testRapidRequestsKeepOnlyLatestTranslation() async throws {
        let (vm, engine, suite) = makeIsolatedContext()
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

        await engine.setDelayMs(80)
        await engine.setResponse("Первый", text: "First sentence", from: .english, to: .russian)
        await engine.setResponse("Второй", text: "Second sentence", from: .english, to: .russian)

        vm.translateCapturedText("First sentence")
        try await Task.sleep(for: .milliseconds(15))
        vm.translateCapturedText("Second sentence")

        try await waitUntil { vm.primaryTranslation == "Второй" && !vm.isTranslating }
        XCTAssertEqual(vm.sourceText, "Second sentence")
    }
}
