using System.IO.Compression;
using System.Security.Cryptography;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Translation;

public sealed class OfflinePackManager
{
    private readonly HttpClient _httpClient;
    private readonly SemaphoreSlim _registryLock = new(1, 1);
    private MozillaModelRegistry? _cachedRegistry;

    public string ModelsRootDirectory { get; }

    public OfflinePackManager(HttpClient? httpClient = null, string? modelsRootDirectory = null)
    {
        _httpClient = httpClient ?? new HttpClient { Timeout = TimeSpan.FromMinutes(3) };
        ModelsRootDirectory = modelsRootDirectory ?? GetDefaultModelsDirectory();
    }

    public static string GetDefaultModelsDirectory()
    {
        var localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        return Path.Combine(localAppData, "TranslateTurbo", "models");
    }

    public string GetPairDirectory(string sourceCode, string targetCode)
    {
        var s = AppLanguage.FromCode(sourceCode).BergamotCode;
        var t = AppLanguage.FromCode(targetCode).BergamotCode;
        return Path.Combine(ModelsRootDirectory, $"{s}-{t}");
    }

    public string GetDirectConfigPath(string sourceCode, string targetCode) =>
        Path.Combine(GetPairDirectory(sourceCode, targetCode), "config.yml");

    public IReadOnlyList<string>? GetInstalledConfigPaths(string sourceCode, string targetCode)
    {
        var s = AppLanguage.FromCode(sourceCode).BergamotCode;
        var t = AppLanguage.FromCode(targetCode).BergamotCode;
        if (s == t)
            return [];

        var direct = GetDirectConfigPath(s, t);
        if (File.Exists(direct))
            return [direct];

        if (s != "en" && t != "en")
        {
            var first = GetDirectConfigPath(s, "en");
            var second = GetDirectConfigPath("en", t);
            if (File.Exists(first) && File.Exists(second))
                return [first, second];
        }

        return null;
    }

    public async Task<LanguagePackStatus> GetPackStatusAsync(
        LanguagePair pair,
        CancellationToken cancellationToken = default)
    {
        var s = pair.Source.BergamotCode;
        var t = pair.Target.BergamotCode;
        if (s == t)
            return LanguagePackStatus.Installed;

        if (GetInstalledConfigPaths(s, t) is not null)
            return LanguagePackStatus.Installed;

        try
        {
            var registry = await GetRegistryAsync(cancellationToken).ConfigureAwait(false);
            return registry.CanTranslate(s, t)
                ? LanguagePackStatus.NeedsDownload
                : LanguagePackStatus.Unsupported;
        }
        catch
        {
            // When offline and registry has not been cached yet, treat as NeedsDownload cleanly.
            return LanguagePackStatus.NeedsDownload;
        }
    }

    public async Task DownloadPackAsync(
        LanguagePair pair,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var s = pair.Source.BergamotCode;
        var t = pair.Target.BergamotCode;
        if (s == t)
        {
            progress?.Report(1.0);
            return;
        }

        var registry = await GetRegistryAsync(cancellationToken).ConfigureAwait(false);
        var plan = registry.ResolveRoute(s, t)
            ?? throw new InvalidOperationException(
                $"No offline Mozilla/Bergamot model found for {pair.Source.ShortBadge} → {pair.Target.ShortBadge}.");

        var stepsToInstall = plan.Steps
            .Where(step => !File.Exists(GetDirectConfigPath(step.SourceLanguage, step.TargetLanguage)))
            .ToList();

        if (stepsToInstall.Count == 0)
        {
            progress?.Report(1.0);
            return;
        }

        for (int idx = 0; idx < stepsToInstall.Count; idx++)
        {
            var step = stepsToInstall[idx];
            var baseFrac = (double)idx / stepsToInstall.Count;
            var spanFrac = 1.0 / stepsToInstall.Count;
            var stepProgress = progress is null
                ? null
                : new Progress<double>(p => progress.Report(Math.Clamp(baseFrac + p * spanFrac, 0.0, 1.0)));

            await DownloadSingleStepAsync(step, stepProgress, cancellationToken).ConfigureAwait(false);
        }

        progress?.Report(1.0);
    }

    public void DeletePack(LanguagePair pair)
    {
        var dir = GetPairDirectory(pair.SourceCode, pair.TargetCode);
        if (Directory.Exists(dir))
        {
            Directory.Delete(dir, recursive: true);
        }
    }

    private async Task<MozillaModelRegistry> GetRegistryAsync(CancellationToken cancellationToken)
    {
        if (_cachedRegistry is not null)
            return _cachedRegistry;

        await _registryLock.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            if (_cachedRegistry is not null)
                return _cachedRegistry;

            Directory.CreateDirectory(ModelsRootDirectory);
            var cachePath = Path.Combine(ModelsRootDirectory, "registry.json");

            string json;
            try
            {
                json = await _httpClient.GetStringAsync(MozillaModelRegistry.DefaultRegistryUrl, cancellationToken)
                    .ConfigureAwait(false);
                await File.WriteAllTextAsync(cachePath, json, cancellationToken).ConfigureAwait(false);
            }
            catch when (File.Exists(cachePath))
            {
                json = await File.ReadAllTextAsync(cachePath, cancellationToken).ConfigureAwait(false);
            }

            _cachedRegistry = MozillaModelRegistry.Parse(json);
            return _cachedRegistry;
        }
        finally
        {
            _registryLock.Release();
        }
    }

    private async Task DownloadSingleStepAsync(
        BergamotModelSpec spec,
        IProgress<double>? progress,
        CancellationToken cancellationToken)
    {
        var pairDir = GetPairDirectory(spec.SourceLanguage, spec.TargetLanguage);
        var stagingDir = Path.Combine(ModelsRootDirectory, $".staging-{spec.SourceLanguage}-{spec.TargetLanguage}-{Guid.NewGuid():N}");
        Directory.CreateDirectory(stagingDir);

        try
        {
            var files = new List<ModelFileDescriptor> { spec.Model, spec.SourceVocab };
            if (!string.Equals(spec.TargetVocab.FileName, spec.SourceVocab.FileName, StringComparison.OrdinalIgnoreCase))
                files.Add(spec.TargetVocab);
            if (spec.LexicalShortlist is not null)
                files.Add(spec.LexicalShortlist);

            for (int i = 0; i < files.Count; i++)
            {
                var file = files[i];
                var baseP = (double)i / files.Count;
                var spanP = 1.0 / files.Count;
                var destFile = Path.Combine(stagingDir, file.FileName);
                await DownloadAndUnpackAsync(
                    file,
                    destFile,
                    p => progress?.Report(baseP + p * spanP),
                    cancellationToken).ConfigureAwait(false);
            }

            var yaml = MozillaModelRegistry.GenerateBergamotConfigYaml(
                spec.Model.FileName,
                spec.SourceVocab.FileName,
                spec.TargetVocab.FileName,
                spec.LexicalShortlist?.FileName);
            await File.WriteAllTextAsync(Path.Combine(stagingDir, "config.yml"), yaml, cancellationToken)
                .ConfigureAwait(false);

            if (Directory.Exists(pairDir))
                Directory.Delete(pairDir, recursive: true);
            Directory.CreateDirectory(ModelsRootDirectory);
            Directory.Move(stagingDir, pairDir);
        }
        finally
        {
            if (Directory.Exists(stagingDir))
            {
                try { Directory.Delete(stagingDir, recursive: true); } catch { /* ignore */ }
            }
        }
    }

    private async Task DownloadAndUnpackAsync(
        ModelFileDescriptor descriptor,
        string targetPath,
        Action<double> onProgress,
        CancellationToken cancellationToken)
    {
        using var response = await _httpClient.GetAsync(
            descriptor.Url,
            HttpCompletionOption.ResponseHeadersRead,
            cancellationToken).ConfigureAwait(false);
        response.EnsureSuccessStatusCode();

        var totalBytes = response.Content.Headers.ContentLength;
        var downloadTemp = targetPath + (descriptor.IsGzipped ? ".gz.tmp" : ".tmp");

        await using (var remoteStream = await response.Content.ReadAsStreamAsync(cancellationToken).ConfigureAwait(false))
        await using (var fileStream = File.Create(downloadTemp))
        {
            var buffer = new byte[81920];
            long received = 0;
            int read;
            while ((read = await remoteStream.ReadAsync(buffer, cancellationToken).ConfigureAwait(false)) > 0)
            {
                await fileStream.WriteAsync(buffer.AsMemory(0, read), cancellationToken).ConfigureAwait(false);
                received += read;
                if (totalBytes is > 0)
                    onProgress(Math.Clamp((double)received / totalBytes.Value, 0.0, 0.92));
            }
        }

        if (descriptor.IsGzipped)
        {
            await using (var gzInput = File.OpenRead(downloadTemp))
            await using (var gzip = new GZipStream(gzInput, CompressionMode.Decompress))
            await using (var output = File.Create(targetPath))
            {
                await gzip.CopyToAsync(output, cancellationToken).ConfigureAwait(false);
            }
            File.Delete(downloadTemp);
        }
        else
        {
            File.Move(downloadTemp, targetPath, overwrite: true);
        }

        if (!string.IsNullOrWhiteSpace(descriptor.UncompressedSha256))
        {
            await using var checkStream = File.OpenRead(targetPath);
            var hashBytes = await SHA256.HashDataAsync(checkStream, cancellationToken).ConfigureAwait(false);
            var hex = Convert.ToHexString(hashBytes).ToLowerInvariant();
            if (!string.Equals(hex, descriptor.UncompressedSha256.Trim(), StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidDataException($"Checksum mismatch for {descriptor.FileName}.");
            }
        }

        onProgress(1.0);
    }
}
