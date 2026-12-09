using BergamotTranslatorSharp;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Translation;

public sealed class BergamotOfflineEngine : IDisposable
{
    private readonly OfflinePackManager _packManager;
    private readonly Dictionary<string, BlockingService> _services = new(StringComparer.OrdinalIgnoreCase);
    private readonly Dictionary<string, SemaphoreSlim> _serviceLocks = new(StringComparer.OrdinalIgnoreCase);
    private readonly object _dictLock = new();
    private bool _disposed;

    public BergamotOfflineEngine(OfflinePackManager packManager)
    {
        _packManager = packManager;
    }

    public bool IsPairInstalled(AppLanguage source, AppLanguage target) =>
        _packManager.GetInstalledConfigPaths(source.BergamotCode, target.BergamotCode) is not null;

    public async Task<string> TranslateAsync(
        string text,
        AppLanguage source,
        AppLanguage target,
        CancellationToken cancellationToken = default)
    {
        ObjectDisposedException.ThrowIf(_disposed, this);

        var src = source.BergamotCode;
        var trg = target.BergamotCode;
        if (src == trg)
            return text;

        var configs = _packManager.GetInstalledConfigPaths(src, trg)
            ?? throw new PackNotInstalledException(new LanguagePair(source.Code, target.Code));

        var key = $"{src}->{trg}";
        var gate = GetOrCreateGate(key);
        await gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            return await Task.Run(() =>
            {
                cancellationToken.ThrowIfCancellationRequested();
                var service = GetOrCreateService(key, configs);
                return service.Translate(text);
            }, cancellationToken).ConfigureAwait(false);
        }
        finally
        {
            gate.Release();
        }
    }

    public async Task PrewarmAsync(IReadOnlyList<LanguagePair> pairs, CancellationToken cancellationToken = default)
    {
        foreach (var pair in pairs.Where(p => p.SourceCode != p.TargetCode).Distinct().Take(4))
        {
            if (cancellationToken.IsCancellationRequested)
                return;
            var configs = _packManager.GetInstalledConfigPaths(pair.Source.BergamotCode, pair.Target.BergamotCode);
            if (configs is null || configs.Count == 0)
                continue;

            try
            {
                _ = await TranslateAsync("ok", pair.Source, pair.Target, cancellationToken).ConfigureAwait(false);
            }
            catch
            {
                // Ignore non-fatal warmup failures
            }
        }
    }

    public void InvalidatePair(LanguagePair pair)
    {
        var key = $"{pair.Source.BergamotCode}->{pair.Target.BergamotCode}";
        lock (_dictLock)
        {
            if (_services.Remove(key, out var service))
            {
                try { service.Dispose(); } catch { /* ignore */ }
            }
        }
    }

    private SemaphoreSlim GetOrCreateGate(string key)
    {
        lock (_dictLock)
        {
            if (!_serviceLocks.TryGetValue(key, out var gate))
            {
                gate = new SemaphoreSlim(1, 1);
                _serviceLocks[key] = gate;
            }
            return gate;
        }
    }

    private BlockingService GetOrCreateService(string key, IReadOnlyList<string> configPaths)
    {
        lock (_dictLock)
        {
            if (_services.TryGetValue(key, out var existing))
                return existing;

            var service = configPaths.Count switch
            {
                1 => new BlockingService(configPaths[0]),
                >= 2 => new BlockingService(configPaths[0], configPaths[1]),
                _ => throw new InvalidOperationException("No Bergamot config file supplied.")
            };
            _services[key] = service;
            return service;
        }
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        lock (_dictLock)
        {
            foreach (var service in _services.Values)
            {
                try { service.Dispose(); } catch { /* ignore */ }
            }
            _services.Clear();
            foreach (var gate in _serviceLocks.Values)
            {
                gate.Dispose();
            }
            _serviceLocks.Clear();
        }
    }
}
