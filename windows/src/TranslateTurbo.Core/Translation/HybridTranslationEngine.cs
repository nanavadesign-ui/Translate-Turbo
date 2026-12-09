using System.Diagnostics;
using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;

namespace TranslateTurbo.Core.Translation;

public sealed class HybridTranslationEngine : ITranslationEngine
{
    private readonly AppSettings _settings;
    private readonly OfflinePackManager _packManager;
    private readonly BergamotOfflineEngine _offlineEngine;
    private readonly OnlineFallbackEngine _onlineEngine;

    public HybridTranslationEngine(
        AppSettings settings,
        OfflinePackManager? packManager = null)
    {
        _settings = settings;
        _packManager = packManager ?? new OfflinePackManager();
        _offlineEngine = new BergamotOfflineEngine(_packManager);
        _onlineEngine = new OnlineFallbackEngine();
    }

    public async Task<TranslationResult> TranslateAsync(
        string text,
        AppLanguage source,
        AppLanguage target,
        CancellationToken cancellationToken = default)
    {
        var trimmed = text.Trim();
        if (string.IsNullOrEmpty(trimmed))
            throw new ArgumentException("Input text cannot be empty.", nameof(text));

        if (source.Code == target.Code)
            return new TranslationResult(text, "Offline", WasCacheHit: false, LatencyMs: 1);

        var sw = Stopwatch.StartNew();

        if (_offlineEngine.IsPairInstalled(source, target))
        {
            var translated = await _offlineEngine.TranslateAsync(text, source, target, cancellationToken)
                .ConfigureAwait(false);
            sw.Stop();
            return new TranslationResult(
                translated,
                "Offline",
                WasCacheHit: false,
                LatencyMs: (int)Math.Max(1, sw.ElapsedMilliseconds));
        }

        if (_settings.AllowOnlineFallback)
        {
            var translated = await _onlineEngine.TranslateAsync(text, source, target, cancellationToken)
                .ConfigureAwait(false);
            sw.Stop();
            return new TranslationResult(
                translated,
                "Online",
                WasCacheHit: false,
                LatencyMs: (int)Math.Max(1, sw.ElapsedMilliseconds));
        }

        throw new PackNotInstalledException(new LanguagePair(source.Code, target.Code));
    }

    public Task<LanguagePackStatus> GetPackStatusAsync(
        LanguagePair pair,
        CancellationToken cancellationToken = default) =>
        _packManager.GetPackStatusAsync(pair, cancellationToken);

    public Task DownloadPackAsync(
        LanguagePair pair,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default) =>
        _packManager.DownloadPackAsync(pair, progress, cancellationToken);

    public void DeletePack(LanguagePair pair)
    {
        _offlineEngine.InvalidatePair(pair);
        _packManager.DeletePack(pair);
    }

    public Task PrewarmAsync(
        IReadOnlyList<LanguagePair> pairs,
        CancellationToken cancellationToken = default) =>
        _offlineEngine.PrewarmAsync(pairs, cancellationToken);

    public void Dispose()
    {
        _offlineEngine.Dispose();
        _onlineEngine.Dispose();
    }
}
