using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Translation;

public interface ITranslationEngine : IDisposable
{
    Task<TranslationResult> TranslateAsync(
        string text,
        AppLanguage source,
        AppLanguage target,
        CancellationToken cancellationToken = default);

    Task<LanguagePackStatus> GetPackStatusAsync(
        LanguagePair pair,
        CancellationToken cancellationToken = default);

    Task DownloadPackAsync(
        LanguagePair pair,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default);

    void DeletePack(LanguagePair pair);

    Task PrewarmAsync(
        IReadOnlyList<LanguagePair> pairs,
        CancellationToken cancellationToken = default);
}
