import Foundation

/// Represents a language supported by Translater Turbo.
public struct AppLanguage: Hashable, Identifiable, Codable, Sendable {
    public let code: String

    public var id: String { code }

    public init(code: String) {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            self.code = "en"
            return
        }
        let normalized = Locale.Language(identifier: trimmed).minimalIdentifier
        self.code = normalized.isEmpty ? trimmed.lowercased() : normalized
    }

    public static let russian = AppLanguage(code: "ru")
    public static let german = AppLanguage(code: "de")
    public static let english = AppLanguage(code: "en")

    public static let coreLanguages: [AppLanguage] = [.russian, .german, .english]

    public var baseCode: String {
        code.split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first
            .map { String($0).lowercased() } ?? code.lowercased()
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

    public var russianName: String {
        switch code {
        case "ru": return "Русский"
        case "de": return "Немецкий"
        case "en": return "Английский"
        case "zh-Hans": return "Китайский (упр.)"
        case "zh-Hant": return "Китайский (трад.)"
        default:
            let locale = Locale(identifier: "ru")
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
            return russianName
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
    case dualGermanEnglish
}

public enum TranslationSpeedMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case turbo
    case accurate

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .turbo: return "Турбо (макс. скорость)"
        case .accurate: return "Точность (высокое качество)"
        }
    }
}
