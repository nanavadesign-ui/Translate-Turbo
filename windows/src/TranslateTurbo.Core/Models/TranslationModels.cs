using System.Text.Json.Serialization;

namespace TranslateTurbo.Core.Models;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum WindowPlacementMode
{
    NearSelection,
    SmartSide,
    TopRight,
    Center
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum QuickTranslateStyle
{
    CompactCard,
    FullWindow
}

public sealed record TranslationResult(
    string TranslatedText,
    string EngineLabel,
    bool WasCacheHit,
    int LatencyMs);

public sealed record TranslationHistoryItem(
    Guid Id,
    DateTimeOffset Timestamp,
    string SourceText,
    string SourceCode,
    string PrimaryTargetCode,
    string PrimaryTranslation,
    string? SecondaryTargetCode = null,
    string? SecondaryTranslation = null);

public sealed class PackNotInstalledException(LanguagePair pair)
    : Exception($"Offline language pack {pair.Source.ShortBadge} → {pair.Target.ShortBadge} is not installed.")
{
    public LanguagePair Pair { get; } = pair;
}
