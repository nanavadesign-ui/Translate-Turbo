using System.Text.RegularExpressions;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Services;

/// <summary>
/// Fast offline language detector tuned for all 20 Translate Turbo languages
/// using Unicode script detection, diacritics, and frequency stopwords.
/// </summary>
public sealed partial class LanguageDetector
{
    private static readonly Dictionary<string, string[]> Stopwords = new(StringComparer.OrdinalIgnoreCase)
    {
        ["en"] = ["the", "is", "are", "was", "were", "and", "or", "with", "for", "that", "this", "have", "from", "you", "not", "can", "will", "how", "what"],
        ["de"] = ["der", "die", "das", "und", "ist", "ein", "eine", "nicht", "mit", "für", "auf", "zu", "ich", "wir", "sie", "es", "wie", "kann", "projekt"],
        ["es"] = ["el", "la", "los", "las", "de", "que", "y", "en", "es", "un", "una", "por", "para", "con", "no", "como", "hola", "gracias"],
        ["fr"] = ["le", "la", "les", "de", "des", "et", "est", "un", "une", "dans", "pour", "avec", "pas", "que", "qui", "vous", "nous", "bonjour"],
        ["it"] = ["il", "lo", "la", "gli", "che", "di", "è", "non", "per", "con", "una", "ciao", "grazie", "sono", "come", "questo"],
        ["pt"] = ["o", "os", "as", "de", "do", "da", "em", "que", "não", "para", "com", "um", "uma", "você", "obrigado", "olá", "como"],
        ["nl"] = ["de", "het", "een", "en", "van", "ik", "je", "is", "dat", "niet", "voor", "met", "zijn", "aan", "dit", "wat"],
        ["pl"] = ["i", "w", "na", "z", "nie", "do", "to", "się", "jest", "że", "co", "jak", "dla", "czy", "cześć", "dziękuję"],
        ["tr"] = ["ve", "bir", "bu", "da", "de", "için", "ile", "ne", "var", "yok", "ben", "sen", "merhaba", "teşekkürler"],
        ["id"] = ["dan", "yang", "di", "ke", "dari", "ini", "itu", "untuk", "dengan", "tidak", "ada", "saya", "kamu", "terima", "kasih"],
        ["vi"] = ["và", "là", "của", "có", "không", "trong", "cho", "tôi", "bạn", "một", "này", "được"],
    };

    private static readonly HashSet<char> RussianSpecific = [.. "ыэёъЫЭЁЪ"];
    private static readonly HashSet<char> UkrainianSpecific = [.. "іїєґІЇЄҐ"];
    private static readonly HashSet<char> GermanSpecific = [.. "äöüßÄÖÜẞ"];
    private static readonly HashSet<char> SpanishSpecific = [.. "ñ¿¡áéíóúÑÁÉÍÓÚ"];
    private static readonly HashSet<char> FrenchSpecific = [.. "àâçéèêëîïôùûüÿœæÀÂÇÉÈÊËÎÏÔÙÛÜŸŒÆ"];
    private static readonly HashSet<char> PortugueseSpecific = [.. "ãõçáéíóúâêôÃÕÇ"];
    private static readonly HashSet<char> PolishSpecific = [.. "ąćęłńóśźżĄĆĘŁŃÓŚŹŻ"];
    private static readonly HashSet<char> TurkishSpecific = [.. "ğşçıİöüĞŞÇÖÜ"];
    private static readonly HashSet<char> VietnameseSpecific = [.. "ăâđêôơưĂÂĐÊÔƠƯảãạắằẳẵặấầẩẫậ"];
    private static readonly HashSet<char> TraditionalHints = [.. "繁體學國會這說為時發經實後對開見體"];

    [GeneratedRegex(@"[\p{L}\p{M}]+", RegexOptions.Compiled)]
    private static partial Regex WordRegex();

    public AppLanguage? DetectLanguage(string text, IReadOnlyList<AppLanguage>? preferredLanguages = null)
    {
        if (string.IsNullOrWhiteSpace(text))
            return null;

        var trimmed = text.Trim();
        if (!trimmed.Any(char.IsLetter))
            return null;

        int cyrillic = 0, russianSpec = 0, ukrainianSpec = 0;
        int cjk = 0, kana = 0, hangul = 0, arabic = 0, devanagari = 0, thai = 0;
        bool hasGerman = false, hasEszett = false, hasSpanish = false, hasFrench = false;
        bool hasPortuguese = false, hasPolish = false, hasTurkish = false, hasVietnamese = false;

        foreach (var ch in trimmed)
        {
            if (ch is >= '\u0400' and <= '\u04FF') cyrillic++;
            else if (ch is (>= '\u3040' and <= '\u309F') or (>= '\u30A0' and <= '\u30FF')) kana++;
            else if (ch is >= '\uAC00' and <= '\uD7AF') hangul++;
            else if (ch is >= '\u4E00' and <= '\u9FFF') cjk++;
            else if (ch is >= '\u0600' and <= '\u06FF') arabic++;
            else if (ch is >= '\u0900' and <= '\u097F') devanagari++;
            else if (ch is >= '\u0E00' and <= '\u0E7F') thai++;

            if (RussianSpecific.Contains(ch)) russianSpec++;
            if (UkrainianSpecific.Contains(ch)) ukrainianSpec++;
            if (GermanSpecific.Contains(ch)) hasGerman = true;
            if (ch is 'ß' or 'ẞ') hasEszett = true;
            if (SpanishSpecific.Contains(ch)) hasSpanish = true;
            if (FrenchSpecific.Contains(ch)) hasFrench = true;
            if (PortugueseSpecific.Contains(ch)) hasPortuguese = true;
            if (PolishSpecific.Contains(ch)) hasPolish = true;
            if (TurkishSpecific.Contains(ch)) hasTurkish = true;
            if (VietnameseSpecific.Contains(ch)) hasVietnamese = true;
        }

        // Non-Latin scripts
        if (kana > 0) return AppLanguage.FromCode("ja");
        if (hangul > 0) return AppLanguage.FromCode("ko");
        if (cjk > 0)
        {
            return trimmed.Any(TraditionalHints.Contains)
                ? AppLanguage.FromCode("zh-Hant")
                : AppLanguage.FromCode("zh-Hans");
        }
        if (arabic > 0) return AppLanguage.FromCode("ar");
        if (devanagari > 0) return AppLanguage.FromCode("hi");
        if (thai > 0) return AppLanguage.FromCode("th");
        if (cyrillic > 0)
        {
            if (ukrainianSpec > 0 && russianSpec == 0) return AppLanguage.FromCode("uk");
            return AppLanguage.Russian;
        }

        // Immediate unambiguous Latin characters
        if (hasVietnamese) return AppLanguage.FromCode("vi");
        if (hasPolish) return AppLanguage.FromCode("pl");
        if (hasEszett) return AppLanguage.German;
        if (trimmed.Contains('ñ') || trimmed.Contains('Ñ') || trimmed.Contains('¿') || trimmed.Contains('¡'))
            return AppLanguage.Spanish;
        if (trimmed.Any(c => c is 'ğ' or 'Ğ' or 'ş' or 'Ş' or 'ı' or 'İ'))
            return AppLanguage.FromCode("tr");

        // Score Latin candidates using stopwords, diacritics, and user preferred languages
        var words = WordRegex().Matches(trimmed)
            .Select(m => m.Value.ToLowerInvariant())
            .ToList();

        var scores = new Dictionary<string, double>(StringComparer.OrdinalIgnoreCase);
        foreach (var (langCode, stopList) in Stopwords)
        {
            double score = 0;
            foreach (var w in words)
            {
                if (stopList.Contains(w))
                    score += 2.0;
            }
            scores[langCode] = score;
        }

        if (hasGerman) scores["de"] = scores.GetValueOrDefault("de") + 2.5;
        if (hasFrench) scores["fr"] = scores.GetValueOrDefault("fr") + 2.0;
        if (hasPortuguese) scores["pt"] = scores.GetValueOrDefault("pt") + 2.0;
        if (hasSpanish) scores["es"] = scores.GetValueOrDefault("es") + 1.5;
        if (hasTurkish) scores["tr"] = scores.GetValueOrDefault("tr") + 1.2;

        if (preferredLanguages is not null)
        {
            for (int i = 0; i < preferredLanguages.Count; i++)
            {
                var code = preferredLanguages[i].BaseCode;
                if (scores.ContainsKey(code))
                {
                    // Gentle tie-break bonus matching user's configured languages
                    scores[code] += 0.35 - (i * 0.05);
                }
            }
        }

        var best = scores.OrderByDescending(kv => kv.Value).FirstOrDefault();
        if (!string.IsNullOrEmpty(best.Key) && best.Value >= 1.5)
            return AppLanguage.FromCode(best.Key);

        if (preferredLanguages is { Count: > 0 })
        {
            var firstAsciiPreferred = preferredLanguages.FirstOrDefault(l =>
                l.BaseCode is not ("ru" or "uk" or "ja" or "ko" or "zh" or "ar" or "hi" or "th"));
            if (firstAsciiPreferred is not null)
                return firstAsciiPreferred;
        }

        return AppLanguage.English;
    }
}
