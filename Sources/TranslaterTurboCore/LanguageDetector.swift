import Foundation
import NaturalLanguage

/// Fast local language detector that adapts its recognition hints to the user's chosen languages.
public struct LanguageDetector: Sendable {
    public init() {}

    private static let russianSpecificLetters = CharacterSet(charactersIn: "ыэёъЫЭЁЪ")
    private static let ukrainianSpecificLetters = CharacterSet(charactersIn: "іїєґІЇЄҐ")
    private static let belarusianSpecificLetters = CharacterSet(charactersIn: "ўЎ")
    private static let serbianSpecificLetters = CharacterSet(charactersIn: "јљњћђџЈЉЊЋЂЏ")
    private static let germanSpecificLetters = CharacterSet(charactersIn: "äöüßÄÖÜẞ")

    public func detectLanguage(
        for text: String,
        preferredLanguages: [AppLanguage] = []
    ) -> AppLanguage? {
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
        let hints = buildHints(from: preferredLanguages)
        if !hints.isEmpty {
            recognizer.languageHints = hints
        }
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

        if hasCyrillic {
            return .russian
        }
        return preferredLanguages.first ?? .english
    }

    private func buildHints(from preferredLanguages: [AppLanguage]) -> [NLLanguage: Double] {
        var ordered: [NLLanguage] = []
        for lang in preferredLanguages {
            let nl = nlLanguage(for: lang)
            if !ordered.contains(nl) {
                ordered.append(nl)
            }
        }

        guard !ordered.isEmpty else {
            return [:]
        }

        // Slight priority to English over German only if both appear in short ambiguous phrases,
        // while keeping user-selected languages balanced.
        let count = Double(ordered.count)
        var rawWeights: [NLLanguage: Double] = [:]
        for (idx, nl) in ordered.enumerated() {
            var weight = 1.0 / count
            if idx == 0 {
                weight += 0.03
            }
            if nl == .german && ordered.contains(.english) {
                weight -= 0.04
            }
            if nl == .english && ordered.contains(.german) {
                weight += 0.04
            }
            rawWeights[nl] = max(0.05, weight)
        }

        let total = rawWeights.values.reduce(0, +)
        guard total > 0 else { return [:] }
        return rawWeights.mapValues { $0 / total }
    }

    private func nlLanguage(for language: AppLanguage) -> NLLanguage {
        switch language.code {
        case "zh-Hans": return .simplifiedChinese
        case "zh-Hant": return .traditionalChinese
        default: return NLLanguage(rawValue: language.code)
        }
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
