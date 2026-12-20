import Foundation

/// Represents a language supported by Translate Turbo.
public struct AppLanguage: Hashable, Identifiable, Codable, Sendable {
    public let code: String

    public var id: String { code }

    public init(code: String) {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            self.code = "en"
            return
        }
        let language = Locale.Language(identifier: trimmed)
        // Chinese is identified by script, not region: the minimal identifier would turn
        // `zh-Hans` into `zh` and `zh-Hant` into `zh-TW`, losing the names and flags.
        if language.languageCode?.identifier == "zh" {
            self.code = language.maximalIdentifier.contains("Hant") ? "zh-Hant" : "zh-Hans"
            return
        }
        let normalized = language.minimalIdentifier
        self.code = normalized.isEmpty ? trimmed.lowercased() : normalized
    }

    private enum CodingKeys: String, CodingKey {
        case code
    }

    /// Stored settings and notes go through the same normalization as new values.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(code: try container.decode(String.self, forKey: .code))
    }

    public static let russian = AppLanguage(code: "ru")
    public static let german = AppLanguage(code: "de")
    public static let english = AppLanguage(code: "en")
    public static let spanish = AppLanguage(code: "es")
    public static let french = AppLanguage(code: "fr")

    public static let popularLanguages: [AppLanguage] = [
        AppLanguage(code: "en"),
        AppLanguage(code: "de"),
        AppLanguage(code: "ru"),
        AppLanguage(code: "es"),
        AppLanguage(code: "fr"),
        AppLanguage(code: "it"),
        AppLanguage(code: "pt"),
        AppLanguage(code: "pl"),
        AppLanguage(code: "uk"),
        AppLanguage(code: "nl"),
        AppLanguage(code: "tr"),
        AppLanguage(code: "ja"),
        AppLanguage(code: "ko"),
        AppLanguage(code: "zh-Hans"),
        AppLanguage(code: "zh-Hant"),
        AppLanguage(code: "ar"),
        AppLanguage(code: "hi"),
        AppLanguage(code: "vi"),
        AppLanguage(code: "id"),
        AppLanguage(code: "th")
    ]

    public static func suggestedNativeLanguage(preferredIdentifier: String? = Locale.preferredLanguages.first) -> AppLanguage {
        guard let preferredIdentifier, !preferredIdentifier.isEmpty else {
            return .english
        }
        let candidate = AppLanguage(code: preferredIdentifier)
        if popularLanguages.contains(candidate) {
            return candidate
        }
        let base = AppLanguage(code: candidate.baseCode)
        if popularLanguages.contains(base) {
            return base
        }
        return candidate
    }

    public static func suggestedPrimaryTarget(for native: AppLanguage) -> AppLanguage {
        native == .english ? .spanish : .english
    }

    public var baseCode: String {
        code.split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first
            .map { String($0).lowercased() } ?? code.lowercased()
    }

    /// One entry per language for menus: regional variants reported by the engine
    /// (`ar-AE`, `ar-SA`, `en-GB`, `pt-PT` …) collapse to their base language, and Chinese
    /// collapses to its two scripts (`zh`, `zh-CN` → `zh-Hans`; `zh-TW`, `zh-HK` → `zh-Hant`).
    public var canonical: AppLanguage {
        if baseCode == "zh" {
            return self
        }
        return code == baseCode ? self : AppLanguage(code: baseCode)
    }

    public var shortBadge: String {
        switch code {
        case "zh-Hans": return "ZH"
        case "zh-Hant": return "TW"
        default: return baseCode.uppercased()
        }
    }

    public var flag: String {
        switch baseCode {
        case "ru": return "🇷🇺"
        case "de": return "🇩🇪"
        case "en": return "🇬🇧"
        case "fr": return "🇫🇷"
        case "es": return "🇪🇸"
        case "it": return "🇮🇹"
        case "pt": return "🇵🇹"
        case "pl": return "🇵🇱"
        case "uk": return "🇺🇦"
        case "ja": return "🇯🇵"
        case "zh": return "🇨🇳"
        case "ko": return "🇰🇷"
        case "tr": return "🇹🇷"
        case "nl": return "🇳🇱"
        case "ar": return "🇸🇦"
        case "hi": return "🇮🇳"
        case "vi": return "🇻🇳"
        case "th": return "🇹🇭"
        case "id": return "🇮🇩"
        default: return "🌐"
        }
    }

    public var displayName: String {
        switch code {
        case "ru": return "Russian"
        case "de": return "German"
        case "en": return "English"
        case "zh-Hans": return "Chinese (Simplified)"
        case "zh-Hant": return "Chinese (Traditional)"
        default:
            let locale = Locale(identifier: "en")
            if let localized = locale.localizedString(forLanguageCode: code) ?? locale.localizedString(forLanguageCode: baseCode) {
                return localized.prefix(1).uppercased() + localized.dropFirst()
            }
            return shortBadge
        }
    }

    public var nativeName: String {
        switch code {
        case "ru": return "Русский"
        case "de": return "Deutsch"
        case "en": return "English"
        default:
            let locale = Locale(identifier: code)
            if let localized = locale.localizedString(forLanguageCode: code) {
                return localized.prefix(1).uppercased() + localized.dropFirst()
            }
            return displayName
        }
    }

    public var speechLocaleCode: String {
        switch baseCode {
        case "ru": return "ru-RU"
        case "de": return "de-DE"
        case "en": return "en-US"
        case "fr": return "fr-FR"
        case "es": return "es-ES"
        case "it": return "it-IT"
        case "pt": return "pt-PT"
        case "pl": return "pl-PL"
        case "uk": return "uk-UA"
        case "ja": return "ja-JP"
        case "ko": return "ko-KR"
        case "tr": return "tr-TR"
        case "nl": return "nl-NL"
        default: return code
        }
    }

    public var localeLanguage: Locale.Language {
        Locale.Language(identifier: code)
    }

    public static func from(localeLanguage: Locale.Language) -> AppLanguage {
        AppLanguage(code: localeLanguage.minimalIdentifier)
    }
}

public enum TranslationOutputMode: String, Codable, Sendable, CaseIterable {
    case single
    case dualTargets
}

public enum TranslationSpeedMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case turbo
    case accurate

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .turbo: return "Turbo (Low Latency)"
        case .accurate: return "Accurate (High Fidelity)"
        }
    }
}

public enum WindowPlacementMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case nearSelection
    case smartSide
    case topRight
    case center

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .nearSelection: return "Near Text (Recommended)"
        case .smartSide: return "Smart Side (Avoids Text)"
        case .topRight: return "Top-Right Corner"
        case .center: return "Center (Spotlight)"
        }
    }

    public var shortTitle: String {
        switch self {
        case .nearSelection: return "Near Text"
        case .smartSide: return "Smart Side"
        case .topRight: return "Top-Right"
        case .center: return "Center"
        }
    }

    public var subtitle: String {
        switch self {
        case .nearSelection:
            return "Compact translation card pops up right next to your selection without covering it."
        case .smartSide:
            return "Docks on the opposite side of the screen from your cursor."
        case .topRight:
            return "Always anchors cleanly in the top-right corner."
        case .center:
            return "Classic floating card centered near the top of your screen."
        }
    }
}

public enum QuickTranslateStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case compactCard
    case fullWindow

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .compactCard: return "Compact Card (Translation Only)"
        case .fullWindow: return "Full Translator Window"
        }
    }

    public var subtitle: String {
        switch self {
        case .compactCard:
            return "Tiny floating card showing only the translation right beside your selection. Press ⌘E anytime to expand."
        case .fullWindow:
            return "Opens the full editor with source text, swap button, and formatting tools."
        }
    }
}
