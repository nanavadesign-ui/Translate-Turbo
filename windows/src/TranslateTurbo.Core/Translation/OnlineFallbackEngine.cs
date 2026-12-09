using System.Text;
using System.Text.Json;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Translation;

public sealed class OnlineFallbackEngine : IDisposable
{
    private readonly HttpClient _httpClient;

    public OnlineFallbackEngine(HttpClient? httpClient = null)
    {
        _httpClient = httpClient ?? new HttpClient { Timeout = TimeSpan.FromSeconds(6) };
    }

    public async Task<string> TranslateAsync(
        string text,
        AppLanguage source,
        AppLanguage target,
        CancellationToken cancellationToken = default)
    {
        var sl = MapOnlineCode(source);
        var tl = MapOnlineCode(target);
        if (sl == tl)
            return text;

        var url =
            $"https://translate.googleapis.com/translate_a/single?client=gtx&sl={Uri.EscapeDataString(sl)}&tl={Uri.EscapeDataString(tl)}&dt=t&q={Uri.EscapeDataString(text)}";

        using var response = await _httpClient.GetAsync(url, cancellationToken).ConfigureAwait(false);
        response.EnsureSuccessStatusCode();

        await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken).ConfigureAwait(false);
        using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken).ConfigureAwait(false);

        if (doc.RootElement.ValueKind != JsonValueKind.Array || doc.RootElement.GetArrayLength() == 0)
            throw new InvalidOperationException("Unexpected translation response format.");

        var segments = doc.RootElement[0];
        if (segments.ValueKind != JsonValueKind.Array)
            throw new InvalidOperationException("Missing translation segments.");

        var sb = new StringBuilder();
        foreach (var segment in segments.EnumerateArray())
        {
            if (segment.ValueKind == JsonValueKind.Array && segment.GetArrayLength() > 0)
            {
                var part = segment[0].GetString();
                if (!string.IsNullOrEmpty(part))
                    sb.Append(part);
            }
        }

        return sb.ToString();
    }

    private static string MapOnlineCode(AppLanguage language) => language.Code switch
    {
        "zh-Hans" => "zh-CN",
        "zh-Hant" => "zh-TW",
        _ => language.BaseCode
    };

    public void Dispose() => _httpClient.Dispose();
}
