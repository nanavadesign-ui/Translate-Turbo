using System.Text;
using System.Text.Json;

namespace TranslateTurbo.Core.Translation;

public sealed record ModelFileDescriptor(
    string Url,
    string FileName,
    bool IsGzipped,
    string? UncompressedSha256 = null);

public sealed record BergamotModelSpec(
    string SourceLanguage,
    string TargetLanguage,
    string Architecture,
    string ReleaseStatus,
    ModelFileDescriptor Model,
    ModelFileDescriptor SourceVocab,
    ModelFileDescriptor TargetVocab,
    ModelFileDescriptor? LexicalShortlist);

public sealed record BergamotRoutePlan(
    bool IsDirect,
    IReadOnlyList<BergamotModelSpec> Steps)
{
    public bool RequiresPivot => !IsDirect && Steps.Count == 2;
}

public sealed class MozillaModelRegistry
{
    public const string DefaultRegistryUrl =
        "https://storage.googleapis.com/moz-fx-translations-data--303e-prod-translations-data/db/models.json";

    public const string DefaultBaseUrl =
        "https://storage.googleapis.com/moz-fx-translations-data--303e-prod-translations-data";

    private readonly Dictionary<(string Source, string Target), BergamotModelSpec> _bestModels = new();

    public int ModelCount => _bestModels.Count;

    public static MozillaModelRegistry Parse(string json)
    {
        var registry = new MozillaModelRegistry();
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;

        var rootBaseUrl = TryGetString(root, "baseUrl") ?? DefaultBaseUrl;
        var candidates = new List<BergamotModelSpec>();

        if (root.ValueKind == JsonValueKind.Object)
        {
            if (root.TryGetProperty("models", out var modelsProp))
            {
                CollectModels(modelsProp, rootBaseUrl, candidates);
            }
            else
            {
                CollectModels(root, rootBaseUrl, candidates);
            }
        }
        else if (root.ValueKind == JsonValueKind.Array)
        {
            CollectModels(root, rootBaseUrl, candidates);
        }

        foreach (var group in candidates.GroupBy(m => (m.SourceLanguage.ToLowerInvariant(), m.TargetLanguage.ToLowerInvariant())))
        {
            var chosen = group
                .OrderByDescending(ScoreCandidate)
                .First();
            registry._bestModels[group.Key] = chosen;
        }

        return registry;
    }

    public BergamotRoutePlan? ResolveRoute(string sourceBergamotCode, string targetBergamotCode)
    {
        var src = NormalizeCode(sourceBergamotCode);
        var trg = NormalizeCode(targetBergamotCode);
        if (src == trg)
            return null;

        if (_bestModels.TryGetValue((src, trg), out var direct))
            return new BergamotRoutePlan(IsDirect: true, Steps: [direct]);

        // Pivot through English when both segments are available
        if (src != "en" && trg != "en"
            && _bestModels.TryGetValue((src, "en"), out var toEn)
            && _bestModels.TryGetValue(("en", trg), out var fromEn))
        {
            return new BergamotRoutePlan(IsDirect: false, Steps: [toEn, fromEn]);
        }

        return null;
    }

    public bool CanTranslate(string sourceBergamotCode, string targetBergamotCode) =>
        NormalizeCode(sourceBergamotCode) == NormalizeCode(targetBergamotCode)
        || ResolveRoute(sourceBergamotCode, targetBergamotCode) is not null;

    public static string GenerateBergamotConfigYaml(
        string modelFileName,
        string sourceVocabFileName,
        string targetVocabFileName,
        string? lexicalShortlistFileName)
    {
        var sb = new StringBuilder();
        sb.AppendLine("relative-paths: true");
        sb.AppendLine("models:");
        sb.AppendLine($"  - {modelFileName}");
        sb.AppendLine("vocabs:");
        sb.AppendLine($"  - {sourceVocabFileName}");
        sb.AppendLine($"  - {targetVocabFileName}");
        if (!string.IsNullOrWhiteSpace(lexicalShortlistFileName))
        {
            sb.AppendLine("shortlist:");
            sb.AppendLine($"  - {lexicalShortlistFileName}");
            sb.AppendLine("  - false");
        }
        sb.AppendLine("beam-size: 1");
        sb.AppendLine("cpu-threads: 0");
        sb.AppendLine("quiet: true");
        return sb.ToString();
    }

    private static void CollectModels(JsonElement element, string fallbackBaseUrl, List<BergamotModelSpec> output)
    {
        if (element.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in element.EnumerateArray())
            {
                if (item.ValueKind == JsonValueKind.Object && TryParseSingleModel(item, fallbackBaseUrl, null) is { } parsed)
                    output.Add(parsed);
            }
            return;
        }

        if (element.ValueKind != JsonValueKind.Object)
            return;

        if (element.TryGetProperty("files", out _))
        {
            if (TryParseSingleModel(element, fallbackBaseUrl, null) is { } single)
                output.Add(single);
            return;
        }

        foreach (var prop in element.EnumerateObject())
        {
            if (prop.Value.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in prop.Value.EnumerateArray())
                {
                    if (item.ValueKind == JsonValueKind.Object && TryParseSingleModel(item, fallbackBaseUrl, prop.Name) is { } parsed)
                        output.Add(parsed);
                }
            }
            else if (prop.Value.ValueKind == JsonValueKind.Object)
            {
                if (TryParseSingleModel(prop.Value, fallbackBaseUrl, prop.Name) is { } parsed)
                    output.Add(parsed);
            }
        }
    }

    private static BergamotModelSpec? TryParseSingleModel(JsonElement obj, string fallbackBaseUrl, string? pairKeyHint)
    {
        if (!obj.TryGetProperty("files", out var files) || files.ValueKind != JsonValueKind.Object)
            return null;

        var baseUrl = TryGetString(obj, "baseUrl") ?? fallbackBaseUrl;

        var src = TryGetString(obj, "sourceLanguage") ?? TryGetString(obj, "from");
        var trg = TryGetString(obj, "targetLanguage") ?? TryGetString(obj, "to");
        if ((string.IsNullOrWhiteSpace(src) || string.IsNullOrWhiteSpace(trg))
            && !string.IsNullOrWhiteSpace(pairKeyHint))
        {
            var parts = pairKeyHint.Split('-', StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length == 2)
            {
                src ??= parts[0];
                trg ??= parts[1];
            }
        }

        if (string.IsNullOrWhiteSpace(src) || string.IsNullOrWhiteSpace(trg))
            return null;

        var modelFile = TryParseFile(files, ["model"], baseUrl);
        if (modelFile is null)
            return null;

        var sharedVocab = TryParseFile(files, ["vocab"], baseUrl);
        var srcVocab = TryParseFile(files, ["srcvocab", "srcVocab", "sourceVocab"], baseUrl) ?? sharedVocab;
        var trgVocab = TryParseFile(files, ["trgvocab", "trgVocab", "targetVocab"], baseUrl) ?? sharedVocab;
        if (srcVocab is null || trgVocab is null)
            return null;

        var lexFile = TryParseFile(files, ["lexicalShortlist", "lex"], baseUrl);
        var architecture = TryGetString(obj, "architecture") ?? "base";
        var releaseStatus = TryGetString(obj, "releaseStatus") ?? "Release";

        return new BergamotModelSpec(
            NormalizeCode(src),
            NormalizeCode(trg),
            architecture,
            releaseStatus,
            modelFile,
            srcVocab,
            trgVocab,
            lexFile);
    }

    private static ModelFileDescriptor? TryParseFile(JsonElement filesObj, string[] candidateKeys, string baseUrl)
    {
        foreach (var key in candidateKeys)
        {
            if (!filesObj.TryGetProperty(key, out var entry) || entry.ValueKind != JsonValueKind.Object)
                continue;

            var rawPath = TryGetString(entry, "path") ?? TryGetString(entry, "url");
            if (string.IsNullOrWhiteSpace(rawPath))
                continue;

            var url = rawPath.StartsWith("http://", StringComparison.OrdinalIgnoreCase)
                      || rawPath.StartsWith("https://", StringComparison.OrdinalIgnoreCase)
                ? rawPath
                : $"{baseUrl.TrimEnd('/')}/{rawPath.TrimStart('/')}";

            var rawFileName = Path.GetFileName(new Uri(url).AbsolutePath);
            var isGzipped = rawFileName.EndsWith(".gz", StringComparison.OrdinalIgnoreCase);
            var fileName = isGzipped ? rawFileName[..^3] : rawFileName;
            var sha = TryGetString(entry, "uncompressedHash");

            return new ModelFileDescriptor(url, fileName, isGzipped, sha);
        }

        return null;
    }

    private static int ScoreCandidate(BergamotModelSpec spec)
    {
        int score = 0;
        if (string.Equals(spec.ReleaseStatus, "Release", StringComparison.OrdinalIgnoreCase))
            score += 100;
        else if (spec.ReleaseStatus.Contains("Beta", StringComparison.OrdinalIgnoreCase))
            score += 20;

        if (spec.Architecture.Contains("base-memory", StringComparison.OrdinalIgnoreCase))
            score += 15;
        else if (spec.Architecture.Contains("base", StringComparison.OrdinalIgnoreCase))
            score += 12;
        else if (spec.Architecture.Contains("tiny", StringComparison.OrdinalIgnoreCase))
            score += 5;

        return score;
    }

    private static string NormalizeCode(string code)
    {
        var trimmed = code.Trim().ToLowerInvariant();
        if (trimmed.StartsWith("zh", StringComparison.Ordinal))
            return "zh";
        var sep = trimmed.IndexOfAny(['-', '_']);
        return sep > 0 ? trimmed[..sep] : trimmed;
    }

    private static string? TryGetString(JsonElement obj, string propertyName)
    {
        if (obj.ValueKind == JsonValueKind.Object
            && obj.TryGetProperty(propertyName, out var prop)
            && prop.ValueKind == JsonValueKind.String)
        {
            return prop.GetString();
        }
        return null;
    }
}
