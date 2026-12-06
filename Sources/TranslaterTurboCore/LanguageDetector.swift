import Foundation
import NaturalLanguage

/// Fast local language detector optimized for Russian, German, and English.
public struct LanguageDetector: Sendable {
    public init() {}

    private static let russianSpecificLetters = CharacterSet(charactersIn: "ыэёъЫЭЁЪ")
    private static let ukrainianSpecificLetters = CharacterSet(charactersIn: "іїєґІЇЄҐ")
    private static let belarusianSpecificLetters = CharacterSet(charactersIn: "ўЎ")
    private static let serbianSpecificLetters = CharacterSet(charactersIn: "јљњћђџЈЉЊЋЂЏ")
    private static let germanSpecificLetters = CharacterSet(charactersIn: "äöüßÄÖÜẞ")

    public func detectLanguage(for text: String) -> AppLanguage? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let hasLetters = trimmed.unicodeScalars.contains { CharacterSet.letters.contains($0) }
        guard hasLetters else { return nil }

        let hasCyrillic = trimmed.unicodeScalars.contains { scalar in
            (0x0400...0x04FF).contains(scalar.value)
        }
        let hasRussianSpecific = trimmed.unicodeScalars.contains {
            Self.russianSpecificLetters.contains($0)
        }
        let hasUkrainianSpecific = trimmed.unicodeScalars.contains {
            Self.ukrainianSpecificLetters.contains($0)
        }
        let hasBelarusianSpecific = trimmed.unicodeScalars.contains {
            Self.belarusianSpecificLetters.contains($0)
        }
        let hasSerbianSpecific = trimmed.unicodeScalars.contains {
            Self.serbianSpecificLetters.contains($0)
        }
        let hasGermanSpecific = trimmed.unicodeScalars.contains {
            Self.germanSpecificLetters.contains($0)
        }
        let hasEszett = trimmed.unicodeScalars.contains { $0.value == 0x00DF || $0.value == 0x1E9E }

        if hasCyrillic && hasRussianSpecific && !hasUkrainianSpecific && !hasBelarusianSpecific && !hasSerbianSpecific {
            return .russian
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.languageHints = [
            .russian: 0.36,
            .english: 0.35,
            .german: 0.29
        ]
        recognizer.processString(trimmed)

        let hypotheses = recognizer.languageHypotheses(withMaximum: 5)
        let dominant = recognizer.dominantLanguage

        if hasCyrillic {
            if hasUkrainianSpecific && dominant == .ukrainian {
                return AppLanguage(code: "uk")
            }
            if !hasUkrainianSpecific && !hasBelarusianSpecific && !hasSerbianSpecific {
                if dominant == .russian || (hypotheses[.russian] ?? 0) >= 0.12 {
                    return .russian
                }
                if trimmed.count < 24 && (dominant == nil || dominant == .undetermined || dominant == .bulgarian || dominant == .ukrainian) {
                    return .russian
                }
            }
        }

        if hasEszett {
            return .german
        }

        if hasGermanSpecific {
            if dominant == .german || (hypotheses[.german] ?? 0) >= 0.15 || dominant == .dutch || dominant == .english || dominant == .undetermined || dominant == nil {
                return .german
            }
        }

        if let dominant, dominant != .undetermined {
            return mapNLLanguage(dominant)
        }

        return hasCyrillic ? .russian : .english
    }

    private func mapNLLanguage(_ language: NLLanguage) -> AppLanguage {
        switch language {
        case .russian:
            return .russian
        case .german:
            return .german
        case .english:
            return .english
        case .simplifiedChinese:
            return AppLanguage(code: "zh-Hans")
        case .traditionalChinese:
            return AppLanguage(code: "zh-Hant")
        default:
            return AppLanguage(code: language.rawValue)
        }
    }
}
