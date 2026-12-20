import Foundation
import Observation

@MainActor
@Observable
public final class TranslatorViewModel {
    public var sourceText: String = ""
    public var isAutoDetectSource: Bool = true
    public var sourceLanguage: AppLanguage
    public var primaryTarget: AppLanguage
    public var secondaryTarget: AppLanguage? = nil
    public var isDualMode: Bool = false

    public var primaryTranslation: String = ""
    public var secondaryTranslation: String = ""

    public var isTranslating: Bool = false
    public var lastLatencyMs: Int? = nil
    public var wasCacheHit: Bool = false
    public var missingPackPair: LanguagePair? = nil
    public var errorMessage: String? = nil

    public var availableLanguages: [AppLanguage] = AppLanguage.popularLanguages
    public var packStatuses: [LanguagePair: LanguagePackStatus] = [:]

    public var isPinned: Bool = false
    public var toastMessage: String? = nil

    public let settings: AppSettings
    public let history: TranslationHistoryStore
    public let notes: WordNotesStore

    private let engine: any TranslationProviding
    private let detector: LanguageDetector
    private let router: LanguageRouter
    private let cacheStore: TranslationCacheDiskStore?

    private var cache = TranslationCache(capacity: 500)
    private var manualTargetOverride: AppLanguage? = nil
    private var manualDualOverride: Bool? = nil

    private var debounceTask: Task<Void, Never>?
    private var translationTask: Task<Void, Never>?
    private var spinnerDelayTask: Task<Void, Never>?
    private var prewarmTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var translationGeneration: UInt64 = 0

    public init(
        engine: any TranslationProviding = AppleTranslationEngine(),
        detector: LanguageDetector = LanguageDetector(),
        router: LanguageRouter = LanguageRouter(),
        settings: AppSettings = AppSettings(),
        history: TranslationHistoryStore = TranslationHistoryStore(),
        notes: WordNotesStore = WordNotesStore(),
        cacheStore: TranslationCacheDiskStore? = nil
    ) {
        self.engine = engine
        self.detector = detector
        self.router = router
        self.settings = settings
        self.history = history
        self.notes = notes
        self.cacheStore = cacheStore
        self.sourceLanguage = settings.primaryTargetLanguage
        self.primaryTarget = settings.nativeLanguage
        self.availableLanguages = Self.mergeLanguages(
            engineLanguages: [],
            prioritizing: settings.preferredLanguages
        )
        if let cached = cacheStore?.load(), !cached.isEmpty {
            self.cache.importEntries(cached)
        }
    }

    public func bootstrap() async {
        let supported = await engine.supportedLanguages()
        availableLanguages = Self.mergeLanguages(
            engineLanguages: supported,
            prioritizing: settings.preferredLanguages
        )
        await refreshLanguageStatus()
        triggerBackgroundPrewarm()
    }

    public func refreshLanguageStatus() async {
        let tracked = settings.trackedLanguagePairs
        let engine = self.engine
        let updated = await withTaskGroup(of: (LanguagePair, LanguagePackStatus).self) { group in
            for pair in tracked {
                group.addTask {
                    let status = await engine.availability(from: pair.source, to: pair.target)
                    return (pair, status)
                }
            }
            var collected: [LanguagePair: LanguagePackStatus] = [:]
            for await (pair, status) in group {
                collected[pair] = status
            }
            return collected
        }
        packStatuses = updated
    }

    public func applyLanguageProfileChange() {
        availableLanguages = Self.mergeLanguages(
            engineLanguages: availableLanguages,
            prioritizing: settings.preferredLanguages
        )
        manualTargetOverride = nil
        manualDualOverride = nil
        applySmartRouting()
        Task { [weak self] in
            guard let self else { return }
            await self.refreshLanguageStatus()
            self.triggerBackgroundPrewarm()
        }
        if !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            runTranslation(recordHistory: false)
        }
    }

    public func flushPersistence() {
        cacheStore?.flush(cache.exportEntries())
        history.flush()
        notes.flush()
    }

    public func waitForCurrentTranslation(timeoutMs: Int) async {
        guard timeoutMs > 0, let task = translationTask else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            final class ResumeGate: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false

                func tryResume(_ continuation: CheckedContinuation<Void, Never>) {
                    lock.lock()
                    let shouldResume = !resumed
                    resumed = true
                    lock.unlock()
                    if shouldResume {
                        continuation.resume()
                    }
                }
            }

            let gate = ResumeGate()
            let timeoutTask = Task {
                try? await Task.sleep(for: .milliseconds(timeoutMs))
                gate.tryResume(continuation)
            }
            Task {
                await task.value
                timeoutTask.cancel()
                gate.tryResume(continuation)
            }
        }
    }

    private func triggerBackgroundPrewarm() {
        let pairsToWarm = Array(
            settings.trackedLanguagePairs
                .filter { packStatuses[$0] == .installed }
                .prefix(4)
        )
        guard !pairsToWarm.isEmpty else { return }
        let engine = self.engine
        let speedMode = settings.speedMode
        prewarmTask?.cancel()
        prewarmTask = Task.detached(priority: .utility) {
            await engine.prewarm(pairs: pairsToWarm, speedMode: speedMode)
        }
    }

    public func handlePackDownloadCompleted() async {
        await engine.invalidateSessions()
        await refreshLanguageStatus()
        runTranslation(recordHistory: true)
    }

    public func translateCapturedText(_ text: String) {
        debounceTask?.cancel()
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        sourceText = cleaned
        isAutoDetectSource = true
        manualTargetOverride = nil
        manualDualOverride = nil
        applySmartRouting()
        runTranslation(recordHistory: true)
    }

    public func openHistoryItem(_ item: TranslationHistoryItem) {
        debounceTask?.cancel()
        sourceText = item.sourceText
        isAutoDetectSource = false
        sourceLanguage = item.sourceLanguage
        manualTargetOverride = item.primaryTarget
        manualDualOverride = (item.secondaryTarget != nil)
        primaryTarget = item.primaryTarget
        secondaryTarget = item.secondaryTarget
        isDualMode = (item.secondaryTarget != nil)
        runTranslation(recordHistory: false)
    }

    public func sourceTextDidChange() {
        debounceTask?.cancel()

        let trimmed = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            translationGeneration &+= 1
            translationTask?.cancel()
            spinnerDelayTask?.cancel()
            primaryTranslation = ""
            secondaryTranslation = ""
            isTranslating = false
            lastLatencyMs = nil
            wasCacheHit = false
            missingPackPair = nil
            errorMessage = nil
            return
        }

        applySmartRouting()

        let delayMs: Int
        if trimmed.count <= 40 {
            delayMs = 85
        } else if trimmed.count <= 160 {
            delayMs = 120
        } else {
            delayMs = 155
        }

        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard let self, !Task.isCancelled else { return }
            self.runTranslation(recordHistory: false)
        }
    }

    public func clearSourceText() {
        sourceText = ""
        sourceTextDidChange()
    }

    public func selectSourceLanguage(_ language: AppLanguage?) {
        debounceTask?.cancel()
        if let language {
            isAutoDetectSource = false
            sourceLanguage = language
        } else {
            isAutoDetectSource = true
        }
        applySmartRouting()
        runTranslation(recordHistory: true)
    }

    public func selectSingleTarget(_ target: AppLanguage) {
        debounceTask?.cancel()
        manualDualOverride = false
        manualTargetOverride = target

        if sourceLanguage == settings.nativeLanguage && target != settings.nativeLanguage {
            // Keep secondary intact when flipping between primary and secondary targets
            if target != settings.primaryTargetLanguage && target != settings.secondaryTargetLanguage {
                settings.primaryTargetLanguage = target
            }
        }

        primaryTarget = target
        secondaryTarget = nil
        isDualMode = false
        runTranslation(recordHistory: true)
    }

    public func toggleDualMode() {
        debounceTask?.cancel()
        let nextDual = !isDualMode
        manualDualOverride = nextDual
        if nextDual {
            manualTargetOverride = nil
            let pair = router.dualTargets(for: sourceLanguage, profile: settings.languageProfile)
            primaryTarget = pair.primary
            secondaryTarget = pair.secondary
            isDualMode = true
        } else {
            let fallback = router.route(
                detectedSource: sourceLanguage,
                textLength: sourceText.trimmingCharacters(in: .whitespacesAndNewlines).count,
                profile: settings.languageProfile,
                autoDualForShortNative: false,
                shortTextThreshold: settings.shortTextThreshold,
                manualTargetOverride: manualTargetOverride,
                manualDualOverride: false
            )
            primaryTarget = fallback.primaryTarget
            secondaryTarget = nil
            isDualMode = false
        }
        runTranslation(recordHistory: true)
    }

    public func cycleQuickTarget() {
        debounceTask?.cancel()
        let nextTarget: AppLanguage
        if isDualMode {
            nextTarget = secondaryTarget ?? router.nextQuickTarget(
                currentSource: sourceLanguage,
                currentTarget: primaryTarget,
                profile: settings.languageProfile
            )
        } else {
            nextTarget = router.nextQuickTarget(
                currentSource: sourceLanguage,
                currentTarget: primaryTarget,
                profile: settings.languageProfile
            )
        }
        selectSingleTarget(nextTarget)
    }

    public func swapLanguages() {
        debounceTask?.cancel()
        let oldSource = sourceLanguage
        let oldTarget = primaryTarget
        let oldTranslated = primaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)

        isAutoDetectSource = false
        sourceLanguage = oldTarget
        manualDualOverride = false
        manualTargetOverride = oldSource
        primaryTarget = oldSource
        secondaryTarget = nil
        isDualMode = false

        if !oldTranslated.isEmpty {
            sourceText = oldTranslated
        }

        runTranslation(recordHistory: true)
    }

    public func recordCurrentInHistoryIfNeeded() {
        history.add(
            sourceText: sourceText,
            sourceLanguage: sourceLanguage,
            primaryTarget: primaryTarget,
            primaryTranslation: primaryTranslation,
            secondaryTarget: secondaryTarget,
            secondaryTranslation: secondaryTranslation.isEmpty ? nil : secondaryTranslation
        )
    }

    // MARK: - Word Notes

    /// Translations currently on screen that can be saved, one per target language.
    private var saveableTranslations: [(target: AppLanguage, text: String)] {
        guard !isTranslating, errorMessage == nil else { return [] }
        let source = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return [] }
        var result: [(AppLanguage, String)] = []
        let primary = primaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primary.isEmpty {
            result.append((primaryTarget, primary))
        }
        if isDualMode, let secondary = secondaryTarget {
            let text = secondaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                result.append((secondary, text))
            }
        }
        return result
    }

    public var canSaveCurrentToNotes: Bool {
        !saveableTranslations.isEmpty
    }

    public var isCurrentSavedToNotes: Bool {
        let source = sourceText
        let language = sourceLanguage
        return saveableTranslations.contains { item in
            notes.contains(sourceText: source, source: language, target: item.target)
        }
    }

    /// Saves the visible translation(s) to Word Notes, or removes them if already saved.
    public func toggleSaveCurrentToNotes() {
        let items = saveableTranslations
        guard !items.isEmpty else { return }
        if isCurrentSavedToNotes {
            for item in items {
                notes.remove(sourceText: sourceText, source: sourceLanguage, target: item.target)
            }
            showToast("Removed from Notes")
        } else {
            for item in items {
                notes.save(
                    sourceText: sourceText,
                    sourceLanguage: sourceLanguage,
                    targetLanguage: item.target,
                    translation: item.text
                )
            }
            let pairs = items.map { "\(sourceLanguage.shortBadge) → \($0.target.shortBadge)" }
            showToast("Saved to Notes · \(pairs.joined(separator: ", "))")
        }
    }

    public func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1300))
            guard let self, !Task.isCancelled else { return }
            self.toastMessage = nil
        }
    }

    public func applySmartRouting() {
        let trimmed = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let detected = isAutoDetectSource
            ? detector.detectLanguage(for: trimmed, preferredLanguages: settings.preferredLanguages)
            : sourceLanguage
        let decision = router.route(
            detectedSource: detected,
            textLength: trimmed.count,
            profile: settings.languageProfile,
            autoDualForShortNative: settings.autoDualForShortNative,
            shortTextThreshold: settings.shortTextThreshold,
            manualTargetOverride: manualTargetOverride,
            manualDualOverride: manualDualOverride
        )
        sourceLanguage = decision.source
        primaryTarget = decision.primaryTarget
        secondaryTarget = decision.secondaryTarget
        isDualMode = decision.isDualMode
    }

    public func runTranslation(recordHistory: Bool) {
        translationGeneration &+= 1
        let generation = translationGeneration

        translationTask?.cancel()
        spinnerDelayTask?.cancel()

        let text = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            primaryTranslation = ""
            secondaryTranslation = ""
            isTranslating = false
            lastLatencyMs = nil
            wasCacheHit = false
            missingPackPair = nil
            errorMessage = nil
            return
        }

        errorMessage = nil
        missingPackPair = nil

        let source = sourceLanguage
        let primary = primaryTarget
        let secondary = secondaryTarget
        let speed = settings.speedMode

        let primaryKey = TranslationCacheKey(
            text: text,
            sourceCode: source.code,
            targetCode: primary.code,
            speedMode: speed
        )
        let cachedPrimary = cache.get(primaryKey)

        if let secondary {
            let secondaryKey = TranslationCacheKey(
                text: text,
                sourceCode: source.code,
                targetCode: secondary.code,
                speedMode: speed
            )
            let cachedSecondary = cache.get(secondaryKey)

            if let cachedPrimary, let cachedSecondary {
                primaryTranslation = cachedPrimary
                secondaryTranslation = cachedSecondary
                isTranslating = false
                wasCacheHit = true
                lastLatencyMs = 0
                if recordHistory {
                    history.add(
                        sourceText: text,
                        sourceLanguage: source,
                        primaryTarget: primary,
                        primaryTranslation: cachedPrimary,
                        secondaryTarget: secondary,
                        secondaryTranslation: cachedSecondary
                    )
                }
                return
            }
        } else if let cachedPrimary {
            primaryTranslation = cachedPrimary
            secondaryTranslation = ""
            isTranslating = false
            wasCacheHit = true
            lastLatencyMs = 0
            if recordHistory {
                history.add(
                    sourceText: text,
                    sourceLanguage: source,
                    primaryTarget: primary,
                    primaryTranslation: cachedPrimary
                )
            }
            return
        }

        spinnerDelayTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(75))
            guard let self, !Task.isCancelled, self.translationGeneration == generation else { return }
            self.isTranslating = true
        }

        let engine = self.engine
        translationTask = Task { [weak self] in
            guard let self else { return }
            let clock = ContinuousClock()
            let start = clock.now

            if let secondary {
                let secondaryKey = TranslationCacheKey(
                    text: text,
                    sourceCode: source.code,
                    targetCode: secondary.code,
                    speedMode: speed
                )
                let cachedSecondary = self.cache.get(secondaryKey)

                async let primaryResult: Result<String, Error> = {
                    if let cachedPrimary {
                        return .success(cachedPrimary)
                    }
                    do {
                        return .success(try await engine.translate(text: text, from: source, to: primary, speedMode: speed))
                    } catch {
                        return .failure(error)
                    }
                }()

                async let secondaryResult: Result<String, Error> = {
                    if let cachedSecondary {
                        return .success(cachedSecondary)
                    }
                    do {
                        return .success(try await engine.translate(text: text, from: source, to: secondary, speedMode: speed))
                    } catch {
                        return .failure(error)
                    }
                }()

                let (pRes, sRes) = await (primaryResult, secondaryResult)
                guard !Task.isCancelled, self.translationGeneration == generation else { return }

                self.spinnerDelayTask?.cancel()
                self.isTranslating = false
                let elapsed = start.duration(to: clock.now)
                self.lastLatencyMs = Self.milliseconds(from: elapsed)
                self.wasCacheHit = false

                var missingPair: LanguagePair?
                var firstError: String?

                var cacheDirty = false
                switch pRes {
                case .success(let value):
                    self.primaryTranslation = value
                    self.cache.set(value, for: primaryKey)
                    cacheDirty = true
                case .failure(let err):
                    self.primaryTranslation = ""
                    if let turboErr = err as? TurboTranslationError,
                       case .packNotInstalled(let s, let t) = turboErr {
                        missingPair = LanguagePair(source: s, target: t)
                    } else if !(err is CancellationError) {
                        firstError = err.localizedDescription
                    }
                }

                switch sRes {
                case .success(let value):
                    self.secondaryTranslation = value
                    self.cache.set(value, for: secondaryKey)
                    cacheDirty = true
                case .failure(let err):
                    self.secondaryTranslation = ""
                    if let turboErr = err as? TurboTranslationError,
                       case .packNotInstalled(let s, let t) = turboErr {
                        missingPair = missingPair ?? LanguagePair(source: s, target: t)
                    } else if !(err is CancellationError) {
                        firstError = firstError ?? err.localizedDescription
                    }
                }

                if cacheDirty {
                    self.cacheStore?.scheduleSave(self.cache.exportEntries())
                }

                self.missingPackPair = missingPair
                self.errorMessage = firstError

                if recordHistory, !self.primaryTranslation.isEmpty {
                    self.history.add(
                        sourceText: text,
                        sourceLanguage: source,
                        primaryTarget: primary,
                        primaryTranslation: self.primaryTranslation,
                        secondaryTarget: secondary,
                        secondaryTranslation: self.secondaryTranslation.isEmpty ? nil : self.secondaryTranslation
                    )
                }
            } else {
                do {
                    let result = try await engine.translate(text: text, from: source, to: primary, speedMode: speed)
                    guard !Task.isCancelled, self.translationGeneration == generation else { return }

                    self.spinnerDelayTask?.cancel()
                    self.isTranslating = false
                    let elapsed = start.duration(to: clock.now)
                    self.lastLatencyMs = Self.milliseconds(from: elapsed)
                    self.wasCacheHit = false
                    self.primaryTranslation = result
                    self.secondaryTranslation = ""
                    self.cache.set(result, for: primaryKey)
                    self.cacheStore?.scheduleSave(self.cache.exportEntries())

                    if recordHistory {
                        self.history.add(
                            sourceText: text,
                            sourceLanguage: source,
                            primaryTarget: primary,
                            primaryTranslation: result
                        )
                    }
                } catch is CancellationError {
                    return
                } catch let turboErr as TurboTranslationError {
                    guard !Task.isCancelled, self.translationGeneration == generation else { return }
                    self.spinnerDelayTask?.cancel()
                    self.isTranslating = false
                    self.primaryTranslation = ""
                    self.secondaryTranslation = ""
                    if case .packNotInstalled(let s, let t) = turboErr {
                        self.missingPackPair = LanguagePair(source: s, target: t)
                    } else {
                        self.errorMessage = turboErr.localizedDescription
                    }
                } catch {
                    guard !Task.isCancelled, self.translationGeneration == generation else { return }
                    self.spinnerDelayTask?.cancel()
                    self.isTranslating = false
                    self.primaryTranslation = ""
                    self.secondaryTranslation = ""
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    static func mergeLanguages(
        engineLanguages: [AppLanguage],
        prioritizing preferred: [AppLanguage]
    ) -> [AppLanguage] {
        var seen = Set<String>()
        var combined: [AppLanguage] = []

        // The user's own picks stay exactly as chosen; everything else is listed once per language.
        for lang in preferred + (AppLanguage.popularLanguages + engineLanguages).map(\.canonical) {
            if seen.insert(lang.code).inserted {
                combined.append(lang)
            }
        }

        let priorityOrder = Dictionary(uniqueKeysWithValues: preferred.enumerated().map { ($0.element.code, $0.offset) })
        combined.sort { lhs, rhs in
            let lRank = priorityOrder[lhs.code] ?? Int.max
            let rRank = priorityOrder[rhs.code] ?? Int.max
            if lRank != rRank {
                return lRank < rRank
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
        return combined
    }

    private static func milliseconds(from duration: Duration) -> Int {
        let components = duration.components
        let msFromSeconds = Int(components.seconds) * 1000
        let msFromAttoseconds = Int(components.attoseconds / 1_000_000_000_000_000)
        return max(1, msFromSeconds + msFromAttoseconds)
    }
}
