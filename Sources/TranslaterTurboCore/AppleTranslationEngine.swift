import Foundation
import Translation

public struct LanguagePair: Equatable, Hashable, Identifiable, Sendable {
    public let source: AppLanguage
    public let target: AppLanguage

    public var id: String { "\(source.code)->\(target.code)" }

    public init(source: AppLanguage, target: AppLanguage) {
        self.source = source
        self.target = target
    }
}

public enum LanguagePackStatus: Equatable, Sendable {
    case installed
    case needsDownload
    case unsupported
}

public enum TurboTranslationError: LocalizedError, Equatable, Sendable {
    case packNotInstalled(source: AppLanguage, target: AppLanguage)
    case unsupportedPair(source: AppLanguage, target: AppLanguage)
    case emptyInput
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .packNotInstalled(let source, let target):
            return "Language pack \(source.shortBadge) → \(target.shortBadge) is not downloaded yet."
        case .unsupportedPair(let source, let target):
            return "\(source.displayName) → \(target.displayName) is not supported by Apple Translation."
        case .emptyInput:
            return "Enter or copy text to translate."
        case .failed(let message):
            return message
        }
    }
}

public protocol TranslationProviding: Sendable {
    func translate(
        text: String,
        from source: AppLanguage,
        to target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) async throws -> String

    func availability(from source: AppLanguage, to target: AppLanguage) async -> LanguagePackStatus
    func supportedLanguages() async -> [AppLanguage]
    func prewarm(pairs: [LanguagePair], speedMode: TranslationSpeedMode) async
    func invalidateSessions() async
}

public extension TranslationProviding {
    func prewarm(pairs: [LanguagePair], speedMode: TranslationSpeedMode) async {}
}

private final class SendableAvailabilityBox: @unchecked Sendable {
    private let checker = LanguageAvailability()

    func status(from source: Locale.Language, to target: Locale.Language?) async -> LanguageAvailability.Status {
        await checker.status(from: source, to: target)
    }

    func supportedLanguages() async -> [Locale.Language] {
        await checker.supportedLanguages
    }
}

private final class SendableSessionBox: @unchecked Sendable {
    let session: TranslationSession

    init(_ session: TranslationSession) {
        self.session = session
    }

    func translate(_ text: String) async throws -> TranslationSession.Response {
        try await session.translate(text)
    }
}

private struct SessionCacheKey: Hashable {
    let sourceCode: String
    let targetCode: String
    let speedMode: TranslationSpeedMode
}

/// High-speed translation engine backed by Apple's on-device `Translation` framework.
public actor AppleTranslationEngine: TranslationProviding {
    private let availabilityBox = SendableAvailabilityBox()
    private var sessions: [SessionCacheKey: SendableSessionBox] = [:]
    private var installedPairs: Set<LanguagePair> = []
    private var cachedSupportedLanguages: [AppLanguage]?

    public init() {}

    public func availability(from source: AppLanguage, to target: AppLanguage) async -> LanguagePackStatus {
        if source == target {
            return .installed
        }
        let pair = LanguagePair(source: source, target: target)
        if installedPairs.contains(pair) {
            return .installed
        }
        let status = await availabilityBox.status(from: source.localeLanguage, to: target.localeLanguage)
        switch status {
        case .installed:
            installedPairs.insert(pair)
            return .installed
        case .supported:
            return .needsDownload
        case .unsupported:
            return .unsupported
        @unknown default:
            return .unsupported
        }
    }

    public func supportedLanguages() async -> [AppLanguage] {
        if let cached = cachedSupportedLanguages {
            return cached
        }
        let raw = await availabilityBox.supportedLanguages()
        var seen = Set<String>()
        var mapped: [AppLanguage] = []
        for lang in raw {
            let appLang = AppLanguage.from(localeLanguage: lang)
            if seen.insert(appLang.code).inserted {
                mapped.append(appLang)
            }
        }

        mapped.sort { lhs, rhs in
            lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }

        if mapped.isEmpty {
            mapped = AppLanguage.popularLanguages
        }
        cachedSupportedLanguages = mapped
        return mapped
    }

    public func prewarm(pairs: [LanguagePair], speedMode: TranslationSpeedMode) async {
        var seen = Set<LanguagePair>()
        var targets: [LanguagePair] = []
        for pair in pairs where pair.source != pair.target {
            if seen.insert(pair).inserted {
                targets.append(pair)
                if targets.count >= 4 {
                    break
                }
            }
        }

        for pair in targets {
            if Task.isCancelled { return }
            let status = await availability(from: pair.source, to: pair.target)
            guard status == .installed else { continue }
            let key = SessionCacheKey(
                sourceCode: pair.source.code,
                targetCode: pair.target.code,
                speedMode: speedMode
            )
            let box = obtainSessionBox(for: key, source: pair.source, target: pair.target, speedMode: speedMode)
            _ = try? await box.translate("ok")
        }
    }

    public func invalidateSessions() async {
        sessions.removeAll()
        installedPairs.removeAll()
        cachedSupportedLanguages = nil
    }

    public func translate(
        text: String,
        from source: AppLanguage,
        to target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TurboTranslationError.emptyInput
        }
        if source == target {
            return text
        }

        let status = await availability(from: source, to: target)
        switch status {
        case .installed:
            break
        case .needsDownload:
            throw TurboTranslationError.packNotInstalled(source: source, target: target)
        case .unsupported:
            throw TurboTranslationError.unsupportedPair(source: source, target: target)
        }

        let key = SessionCacheKey(sourceCode: source.code, targetCode: target.code, speedMode: speedMode)

        do {
            let box = obtainSessionBox(for: key, source: source, target: target, speedMode: speedMode)
            let response = try await box.translate(text)
            return response.targetText
        } catch TranslationError.alreadyCancelled {
            sessions.removeValue(forKey: key)
            let freshBox = obtainSessionBox(for: key, source: source, target: target, speedMode: speedMode)
            let response = try await freshBox.translate(text)
            return response.targetText
        } catch TranslationError.notInstalled {
            sessions.removeValue(forKey: key)
            installedPairs.remove(LanguagePair(source: source, target: target))
            throw TurboTranslationError.packNotInstalled(source: source, target: target)
        } catch TranslationError.unsupportedLanguagePairing,
                TranslationError.unsupportedSourceLanguage,
                TranslationError.unsupportedTargetLanguage {
            throw TurboTranslationError.unsupportedPair(source: source, target: target)
        } catch let error as TranslationError {
            throw TurboTranslationError.failed(error.localizedDescription)
        } catch {
            if error is CancellationError {
                throw error
            }
            throw TurboTranslationError.failed(error.localizedDescription)
        }
    }

    private func obtainSessionBox(
        for key: SessionCacheKey,
        source: AppLanguage,
        target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) -> SendableSessionBox {
        if let existing = sessions[key] {
            return existing
        }

        let session: TranslationSession
        if #available(macOS 26.4, *) {
            let strategy: TranslationSession.Strategy = (speedMode == .turbo) ? .lowLatency : .highFidelity
            session = TranslationSession(
                installedSource: source.localeLanguage,
                target: target.localeLanguage,
                preferredStrategy: strategy
            )
        } else {
            session = TranslationSession(
                installedSource: source.localeLanguage,
                target: target.localeLanguage
            )
        }

        let box = SendableSessionBox(session)
        sessions[key] = box
        return box
    }
}
