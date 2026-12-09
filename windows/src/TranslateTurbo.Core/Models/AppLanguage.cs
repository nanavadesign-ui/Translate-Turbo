using System.Globalization;

namespace TranslateTurbo.Core.Models;

public sealed record AppLanguage(
    string Code,
    string DisplayName,
    string NativeName,
    string ShortBadge,
    string SpeechLocale)
{
    public string BaseCode
    {
        get
        {
            var sep = Code.IndexOfAny(['-', '_']);
            return sep > 0 ? Code[..sep].ToLowerInvariant() : Code.ToLowerInvariant();
        }
    }

    public string BergamotCode => Code switch
    {
        "zh-Hans" or "zh-Hant" => "zh",
        _ => BaseCode
    };

    public static readonly AppLanguage English = new("en", "English", "English", "EN", "en-US");
    public static readonly AppLanguage German = new("de", "German", "Deutsch", "DE", "de-DE");
    public static readonly AppLanguage Russian = new("ru", "Russian", "Русский", "RU", "ru-RU");
    public static readonly AppLanguage Spanish = new("es", "Spanish", "Español", "ES", "es-ES");
    public static readonly AppLanguage French = new("fr", "French", "Français", "FR", "fr-FR");

    public static IReadOnlyList<AppLanguage> PopularLanguages { get; } =
    [
        English,
        German,
        Russian,
        Spanish,
        French,
        new("it", "Italian", "Italiano", "IT", "it-IT"),
        new("pt", "Portuguese", "Português", "PT", "pt-PT"),
        new("pl", "Polish", "Polski", "PL", "pl-PL"),
        new("uk", "Ukrainian", "Українська", "UK", "uk-UA"),
        new("nl", "Dutch", "Nederlands", "NL", "nl-NL"),
        new("tr", "Turkish", "Türkçe", "TR", "tr-TR"),
        new("ja", "Japanese", "日本語", "JA", "ja-JP"),
        new("ko", "Korean", "한국어", "KO", "ko-KR"),
        new("zh-Hans", "Chinese (Simplified)", "简体中文", "ZH", "zh-CN"),
        new("zh-Hant", "Chinese (Traditional)", "繁體中文", "TW", "zh-TW"),
        new("ar", "Arabic", "العربية", "AR", "ar-SA"),
        new("hi", "Hindi", "हिन्दी", "HI", "hi-IN"),
        new("vi", "Vietnamese", "Tiếng Việt", "VI", "vi-VN"),
        new("id", "Indonesian", "Bahasa Indonesia", "ID", "id-ID"),
        new("th", "Thai", "ไทย", "TH", "th-TH"),
    ];

    public static AppLanguage FromCode(string? code)
    {
        if (string.IsNullOrWhiteSpace(code))
            return English;

        var trimmed = code.Trim();
        var exact = PopularLanguages.FirstOrDefault(
            l => string.Equals(l.Code, trimmed, StringComparison.OrdinalIgnoreCase));
        if (exact is not null)
            return exact;

        if (trimmed.StartsWith("zh", StringComparison.OrdinalIgnoreCase))
        {
            if (trimmed.Contains("hant", StringComparison.OrdinalIgnoreCase)
                || trimmed.Contains("tw", StringComparison.OrdinalIgnoreCase)
                || trimmed.Contains("hk", StringComparison.OrdinalIgnoreCase))
            {
                return PopularLanguages.First(l => l.Code == "zh-Hant");
            }
            return PopularLanguages.First(l => l.Code == "zh-Hans");
        }

        var sep = trimmed.IndexOfAny(['-', '_']);
        var basePart = (sep > 0 ? trimmed[..sep] : trimmed).ToLowerInvariant();
        var byBase = PopularLanguages.FirstOrDefault(
            l => string.Equals(l.BaseCode, basePart, StringComparison.OrdinalIgnoreCase));
        if (byBase is not null)
            return byBase;

        var badge = basePart.ToUpperInvariant();
        return new AppLanguage(basePart, badge, badge, badge, basePart);
    }

    public static AppLanguage SuggestedNativeLanguage(string? cultureName = null)
    {
        var name = cultureName ?? CultureInfo.CurrentUICulture.Name;
        if (string.IsNullOrWhiteSpace(name))
            return English;
        return FromCode(name);
    }

    public static AppLanguage SuggestedPrimaryTarget(AppLanguage native) =>
        native.Code == English.Code ? Spanish : English;

    public override string ToString() => $"{DisplayName} ({ShortBadge})";
}
