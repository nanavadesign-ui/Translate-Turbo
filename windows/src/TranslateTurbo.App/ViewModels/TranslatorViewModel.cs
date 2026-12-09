using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading;
using System.Threading.Tasks;
using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using TranslateTurbo.Core.Translation;

namespace TranslateTurbo.App.ViewModels;

public sealed class TranslatorViewModel : INotifyPropertyChanged, IDisposable
{
    private readonly ITranslationEngine _engine;
    private readonly LanguageDetector _detector = new();
    private readonly LanguageRouter _router = new();
    private readonly TranslationCache _cache = new(500);
    private readonly TranslationCacheDiskStore _cacheStore;

    private string _sourceText = string.Empty;
    private bool _isAutoDetectSource = true;
    private AppLanguage _sourceLanguage;
    private AppLanguage _primaryTarget;
    private AppLanguage? _secondaryTarget;
    private bool _isDualMode;

    private string _primaryTranslation = string.Empty;
    private string _secondaryTranslation = string.Empty;
    private string _engineLabel = "Offline";
    private bool _isTranslating;
    private int? _lastLatencyMs;
    private bool _wasCacheHit;
    private LanguagePair? _missingPackPair;
    private string? _errorMessage;
    private string? _toastMessage;
    private bool _isPinned;
    private bool _isDownloadingPack;
    private double _downloadProgress;
    private IReadOnlyDictionary<LanguagePair, LanguagePackStatus> _packStatuses =
        new Dictionary<LanguagePair, LanguagePackStatus>();

    private AppLanguage? _manualTargetOverride;
    private bool? _manualDualOverride;

    private CancellationTokenSource? _debounceCts;
    private CancellationTokenSource? _translationCts;
    private Task? _currentTranslationTask;
    private CancellationTokenSource? _toastCts;
    private long _generation;

    public AppSettings Settings { get; }
    public TranslationHistoryStore History { get; }

    public event PropertyChangedEventHandler? PropertyChanged;

    public TranslatorViewModel(
        AppSettings settings,
        TranslationHistoryStore history,
        ITranslationEngine engine,
        TranslationCacheDiskStore? cacheStore = null)
    {
        Settings = settings;
        History = history;
        _engine = engine;
        _cacheStore = cacheStore ?? new TranslationCacheDiskStore();

        var loaded = _cacheStore.Load();
        if (loaded.Count > 0)
            _cache.ImportEntries(loaded);

        _sourceLanguage = settings.PrimaryTargetLanguage;
        _primaryTarget = settings.NativeLanguage;
    }

    public string SourceText
    {
        get => _sourceText;
        private set => SetField(ref _sourceText, value);
    }

    public bool IsAutoDetectSource
    {
        get => _isAutoDetectSource;
        private set => SetField(ref _isAutoDetectSource, value);
    }

    public AppLanguage SourceLanguage
    {
        get => _sourceLanguage;
        private set => SetField(ref _sourceLanguage, value);
    }

    public AppLanguage PrimaryTarget
    {
        get => _primaryTarget;
        private set => SetField(ref _primaryTarget, value);
    }

    public AppLanguage? SecondaryTarget
    {
        get => _secondaryTarget;
        private set => SetField(ref _secondaryTarget, value);
    }

    public bool IsDualMode
    {
        get => _isDualMode;
        private set => SetField(ref _isDualMode, value);
    }

    public string PrimaryTranslation
    {
        get => _primaryTranslation;
        private set => SetField(ref _primaryTranslation, value);
    }

    public string SecondaryTranslation
    {
        get => _secondaryTranslation;
        private set => SetField(ref _secondaryTranslation, value);
    }

    public string EngineLabel
    {
        get => _engineLabel;
        private set => SetField(ref _engineLabel, value);
    }

    public bool IsTranslating
    {
        get => _isTranslating;
        private set => SetField(ref _isTranslating, value);
    }

    public int? LastLatencyMs
    {
        get => _lastLatencyMs;
        private set => SetField(ref _lastLatencyMs, value);
    }

    public bool WasCacheHit
    {
        get => _wasCacheHit;
        private set => SetField(ref _wasCacheHit, value);
    }

    public LanguagePair? MissingPackPair
    {
        get => _missingPackPair;
        private set => SetField(ref _missingPackPair, value);
    }

    public string? ErrorMessage
    {
        get => _errorMessage;
        private set => SetField(ref _errorMessage, value);
    }

    public string? ToastMessage
    {
        get => _toastMessage;
        private set => SetField(ref _toastMessage, value);
    }

    public bool IsPinned
    {
        get => _isPinned;
        set => SetField(ref _isPinned, value);
    }

    public bool IsDownloadingPack
    {
        get => _isDownloadingPack;
        private set => SetField(ref _isDownloadingPack, value);
    }

    public double DownloadProgress
    {
        get => _downloadProgress;
        private set => SetField(ref _downloadProgress, value);
    }

    public IReadOnlyDictionary<LanguagePair, LanguagePackStatus> PackStatuses
    {
        get => _packStatuses;
        private set => SetField(ref _packStatuses, value);
    }

    public async Task BootstrapAsync()
    {
        await RefreshPackStatusesAsync().ConfigureAwait(true);
        TriggerBackgroundPrewarm();
    }

    public async Task RefreshPackStatusesAsync()
    {
        var tracked = Settings.TrackedLanguagePairs;
        var tasks = tracked.Select(async pair =>
        {
            var status = await _engine.GetPackStatusAsync(pair).ConfigureAwait(false);
            return (pair, status);
        });
        var results = await Task.WhenAll(tasks).ConfigureAwait(true);

        var updated = new Dictionary<LanguagePair, LanguagePackStatus>();
        foreach (var (pair, status) in results)
            updated[pair] = status;
        PackStatuses = updated;
    }

    public void TriggerBackgroundPrewarm()
    {
        var installed = Settings.TrackedLanguagePairs
            .Where(p => PackStatuses.TryGetValue(p, out var st) && st == LanguagePackStatus.Installed)
            .Take(4)
            .ToList();

        if (installed.Count > 0)
            _ = Task.Run(() => _engine.PrewarmAsync(installed));
    }

    public void ApplyLanguageProfileChange()
    {
        _manualTargetOverride = null;
        _manualDualOverride = null;
        ApplySmartRouting();
        _ = BootstrapAsync();
        if (!string.IsNullOrWhiteSpace(SourceText))
            RunTranslation(recordHistory: false);
    }

    public void TranslateCapturedText(string text)
    {
        _debounceCts?.Cancel();
        SourceText = text.Trim();
        IsAutoDetectSource = true;
        _manualTargetOverride = null;
        _manualDualOverride = null;
        ApplySmartRouting();
        RunTranslation(recordHistory: true);
    }

    public void UpdateSourceTextFromEditor(string text)
    {
        if (text == _sourceText)
            return;

        _debounceCts?.Cancel();
        SourceText = text;

        var trimmed = text.Trim();
        if (string.IsNullOrEmpty(trimmed))
        {
            Interlocked.Increment(ref _generation);
            _translationCts?.Cancel();
            PrimaryTranslation = string.Empty;
            SecondaryTranslation = string.Empty;
            IsTranslating = false;
            LastLatencyMs = null;
            WasCacheHit = false;
            MissingPackPair = null;
            ErrorMessage = null;
            return;
        }

        ApplySmartRouting();

        int delayMs = trimmed.Length <= 40 ? 85 : trimmed.Length <= 160 ? 120 : 155;
        var cts = new CancellationTokenSource();
        _debounceCts = cts;
        var token = cts.Token;

        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(delayMs, token).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                return;
            }
        }).ContinueWith(
            t =>
            {
                if (!token.IsCancellationRequested)
                    RunTranslation(recordHistory: false);
            },
            CancellationToken.None,
            TaskContinuationOptions.NotOnCanceled,
            TaskScheduler.FromCurrentSynchronizationContext());
    }

    public async Task WaitForCurrentTranslationAsync(int timeoutMs)
    {
        var task = _currentTranslationTask;
        if (task is null || task.IsCompleted || timeoutMs <= 0)
            return;

        await Task.WhenAny(task, Task.Delay(timeoutMs)).ConfigureAwait(true);
    }

    public void OpenHistoryItem(TranslationHistoryItem item)
    {
        _debounceCts?.Cancel();
        SourceText = item.SourceText;
        IsAutoDetectSource = false;
        SourceLanguage = AppLanguage.FromCode(item.SourceCode);
        _manualTargetOverride = AppLanguage.FromCode(item.PrimaryTargetCode);
        _manualDualOverride = !string.IsNullOrEmpty(item.SecondaryTargetCode);
        PrimaryTarget = AppLanguage.FromCode(item.PrimaryTargetCode);
        SecondaryTarget = string.IsNullOrEmpty(item.SecondaryTargetCode)
            ? null
            : AppLanguage.FromCode(item.SecondaryTargetCode);
        IsDualMode = SecondaryTarget is not null;
        RunTranslation(recordHistory: false);
    }

    public void SelectSourceLanguage(AppLanguage? language)
    {
        _debounceCts?.Cancel();
        if (language is not null)
        {
            IsAutoDetectSource = false;
            SourceLanguage = language;
        }
        else
        {
            IsAutoDetectSource = true;
        }
        ApplySmartRouting();
        RunTranslation(recordHistory: true);
    }

    public void SelectSingleTarget(AppLanguage target)
    {
        _debounceCts?.Cancel();
        _manualDualOverride = false;
        _manualTargetOverride = target;
        if (SourceLanguage.Code == Settings.NativeLanguage.Code && target.Code != Settings.NativeLanguage.Code)
        {
            if (target.Code != Settings.PrimaryTargetLanguage.Code
                && target.Code != Settings.SecondaryTargetLanguage?.Code)
            {
                Settings.PrimaryTargetLanguage = target;
            }
        }
        PrimaryTarget = target;
        SecondaryTarget = null;
        IsDualMode = false;
        RunTranslation(recordHistory: true);
    }

    public void ToggleDualMode()
    {
        _debounceCts?.Cancel();
        var nextDual = !IsDualMode;
        _manualDualOverride = nextDual;
        if (nextDual)
        {
            _manualTargetOverride = null;
            var (primary, secondary) = _router.DualTargets(SourceLanguage, Settings.LanguageProfile);
            PrimaryTarget = primary;
            SecondaryTarget = secondary;
            IsDualMode = true;
        }
        else
        {
            var decision = _router.Route(
                SourceLanguage,
                SourceText.Trim().Length,
                Settings.LanguageProfile,
                autoDualForShortNative: false,
                Settings.ShortTextThreshold,
                _manualTargetOverride,
                manualDualOverride: false);
            PrimaryTarget = decision.PrimaryTarget;
            SecondaryTarget = null;
            IsDualMode = false;
        }
        RunTranslation(recordHistory: true);
    }

    public void CycleQuickTarget()
    {
        _debounceCts?.Cancel();
        var nextTarget = IsDualMode
            ? (SecondaryTarget ?? _router.NextQuickTarget(SourceLanguage, PrimaryTarget, Settings.LanguageProfile))
            : _router.NextQuickTarget(SourceLanguage, PrimaryTarget, Settings.LanguageProfile);
        SelectSingleTarget(nextTarget);
    }

    public void SwapLanguages()
    {
        _debounceCts?.Cancel();
        var oldSource = SourceLanguage;
        var oldTarget = PrimaryTarget;
        var oldTranslated = PrimaryTranslation.Trim();

        IsAutoDetectSource = false;
        SourceLanguage = oldTarget;
        _manualDualOverride = false;
        _manualTargetOverride = oldSource;
        PrimaryTarget = oldSource;
        SecondaryTarget = null;
        IsDualMode = false;

        if (!string.IsNullOrEmpty(oldTranslated))
            SourceText = oldTranslated;

        RunTranslation(recordHistory: true);
    }

    public void RecordCurrentInHistoryIfNeeded()
    {
        History.Add(
            SourceText,
            SourceLanguage,
            PrimaryTarget,
            PrimaryTranslation,
            SecondaryTarget,
            string.IsNullOrEmpty(SecondaryTranslation) ? null : SecondaryTranslation);
    }

    public void ShowToast(string message)
    {
        _toastCts?.Cancel();
        _toastCts?.Dispose();
        var cts = new CancellationTokenSource();
        _toastCts = cts;
        ToastMessage = message;

        _ = ClearToastLaterAsync(cts.Token);
    }

    private async Task ClearToastLaterAsync(CancellationToken token)
    {
        try
        {
            await Task.Delay(1300, token).ConfigureAwait(true);
            if (!token.IsCancellationRequested)
                ToastMessage = null;
        }
        catch (OperationCanceledException)
        {
            // Replaced by newer toast
        }
    }

    public async Task DownloadPackAsync(LanguagePair pair)
    {
        if (IsDownloadingPack)
            return;

        IsDownloadingPack = true;
        DownloadProgress = 0.02;
        ErrorMessage = null;
        try
        {
            var progress = new Progress<double>(p => DownloadProgress = p);
            await _engine.DownloadPackAsync(pair, progress).ConfigureAwait(true);
            await RefreshPackStatusesAsync().ConfigureAwait(true);
            TriggerBackgroundPrewarm();
            MissingPackPair = null;
            ShowToast($"Downloaded {pair.Source.ShortBadge} → {pair.Target.ShortBadge}");
            if (!string.IsNullOrWhiteSpace(SourceText))
                RunTranslation(recordHistory: true);
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
        finally
        {
            IsDownloadingPack = false;
            DownloadProgress = 0;
        }
    }

    public void DeletePack(LanguagePair pair)
    {
        _engine.DeletePack(pair);
        _ = RefreshPackStatusesAsync();
    }

    public void FlushPersistence()
    {
        _cacheStore.Flush(_cache.ExportEntries());
        History.Flush();
    }

    private void ApplySmartRouting()
    {
        var trimmed = SourceText.Trim();
        var detected = IsAutoDetectSource
            ? _detector.DetectLanguage(trimmed, Settings.PreferredLanguages)
            : SourceLanguage;

        var decision = _router.Route(
            detected,
            trimmed.Length,
            Settings.LanguageProfile,
            Settings.AutoDualForShortNative,
            Settings.ShortTextThreshold,
            _manualTargetOverride,
            _manualDualOverride);

        SourceLanguage = decision.Source;
        PrimaryTarget = decision.PrimaryTarget;
        SecondaryTarget = decision.SecondaryTarget;
        IsDualMode = decision.IsDualMode;
    }

    private void RunTranslation(bool recordHistory)
    {
        var generation = Interlocked.Increment(ref _generation);
        _translationCts?.Cancel();
        _translationCts?.Dispose();

        var text = SourceText.Trim();
        if (string.IsNullOrEmpty(text))
        {
            PrimaryTranslation = string.Empty;
            SecondaryTranslation = string.Empty;
            IsTranslating = false;
            LastLatencyMs = null;
            WasCacheHit = false;
            MissingPackPair = null;
            ErrorMessage = null;
            _currentTranslationTask = null;
            return;
        }

        ErrorMessage = null;
        MissingPackPair = null;

        var source = SourceLanguage;
        var primary = PrimaryTarget;
        var secondary = SecondaryTarget;

        var primaryKey = new TranslationCacheKey(text, source.Code, primary.Code);
        bool hasPrimaryHit = _cache.TryGet(primaryKey, out var primaryHit);

        if (secondary is not null)
        {
            var secondaryKey = new TranslationCacheKey(text, source.Code, secondary.Code);
            bool hasSecondaryHit = _cache.TryGet(secondaryKey, out var secondaryHit);

            if (hasPrimaryHit && hasSecondaryHit)
            {
                PrimaryTranslation = primaryHit.Value;
                SecondaryTranslation = secondaryHit.Value;
                EngineLabel = primaryHit.EngineLabel;
                IsTranslating = false;
                WasCacheHit = true;
                LastLatencyMs = 0;
                _currentTranslationTask = null;

                if (recordHistory)
                    History.Add(text, source, primary, primaryHit.Value, secondary, secondaryHit.Value);
                return;
            }
        }
        else if (hasPrimaryHit)
        {
            PrimaryTranslation = primaryHit.Value;
            SecondaryTranslation = string.Empty;
            EngineLabel = primaryHit.EngineLabel;
            IsTranslating = false;
            WasCacheHit = true;
            LastLatencyMs = 0;
            _currentTranslationTask = null;

            if (recordHistory)
                History.Add(text, source, primary, primaryHit.Value);
            return;
        }

        var cts = new CancellationTokenSource();
        _translationCts = cts;
        _currentTranslationTask = ExecuteTranslationAsync(
            generation,
            text,
            source,
            primary,
            secondary,
            recordHistory,
            cts.Token);
    }

    private async Task ExecuteTranslationAsync(
        long generation,
        string text,
        AppLanguage source,
        AppLanguage primary,
        AppLanguage? secondary,
        bool recordHistory,
        CancellationToken token)
    {
        _ = Task.Delay(75, token).ContinueWith(
            _ =>
            {
                if (!token.IsCancellationRequested && Interlocked.Read(ref _generation) == generation)
                    IsTranslating = true;
            },
            token,
            TaskContinuationOptions.OnlyOnRanToCompletion,
            TaskScheduler.FromCurrentSynchronizationContext());

        var sw = Stopwatch.StartNew();

        try
        {
            if (secondary is not null)
            {
                var pTask = TranslateWithCacheOrEngineAsync(text, source, primary, token);
                var sTask = TranslateWithCacheOrEngineAsync(text, source, secondary, token);
                await Task.WhenAll(pTask, sTask).ConfigureAwait(true);

                if (token.IsCancellationRequested || Interlocked.Read(ref _generation) != generation)
                    return;

                sw.Stop();
                IsTranslating = false;
                LastLatencyMs = (int)Math.Max(1, sw.ElapsedMilliseconds);
                WasCacheHit = false;

                var pOutcome = pTask.Result;
                var sOutcome = sTask.Result;

                if (pOutcome.Result is not null)
                    PrimaryTranslation = pOutcome.Result.TranslatedText;
                else
                    PrimaryTranslation = string.Empty;

                if (sOutcome.Result is not null)
                    SecondaryTranslation = sOutcome.Result.TranslatedText;
                else
                    SecondaryTranslation = string.Empty;

                EngineLabel = pOutcome.Result?.EngineLabel ?? sOutcome.Result?.EngineLabel ?? "Offline";
                MissingPackPair = pOutcome.MissingPack ?? sOutcome.MissingPack;
                ErrorMessage = pOutcome.Error ?? sOutcome.Error;

                if (pOutcome.CacheUpdated || sOutcome.CacheUpdated)
                    _cacheStore.ScheduleSave(_cache.ExportEntries());

                if (recordHistory && !string.IsNullOrEmpty(PrimaryTranslation))
                {
                    History.Add(
                        text,
                        source,
                        primary,
                        PrimaryTranslation,
                        secondary,
                        string.IsNullOrEmpty(SecondaryTranslation) ? null : SecondaryTranslation);
                }
            }
            else
            {
                var res = await _engine.TranslateAsync(text, source, primary, token).ConfigureAwait(true);
                if (token.IsCancellationRequested || Interlocked.Read(ref _generation) != generation)
                    return;

                sw.Stop();
                IsTranslating = false;
                LastLatencyMs = (int)Math.Max(1, sw.ElapsedMilliseconds);
                WasCacheHit = false;
                EngineLabel = res.EngineLabel;
                PrimaryTranslation = res.TranslatedText;
                SecondaryTranslation = string.Empty;

                _cache.Set(new TranslationCacheKey(text, source.Code, primary.Code), res.TranslatedText, res.EngineLabel);
                _cacheStore.ScheduleSave(_cache.ExportEntries());

                if (recordHistory)
                    History.Add(text, source, primary, res.TranslatedText);
            }
        }
        catch (OperationCanceledException)
        {
            // Superseded
        }
        catch (PackNotInstalledException packEx)
        {
            if (token.IsCancellationRequested || Interlocked.Read(ref _generation) != generation)
                return;
            IsTranslating = false;
            PrimaryTranslation = string.Empty;
            SecondaryTranslation = string.Empty;
            MissingPackPair = packEx.Pair;
        }
        catch (Exception ex)
        {
            if (token.IsCancellationRequested || Interlocked.Read(ref _generation) != generation)
                return;
            IsTranslating = false;
            PrimaryTranslation = string.Empty;
            SecondaryTranslation = string.Empty;
            ErrorMessage = ex.Message;
        }
    }

    private async Task<(TranslationResult? Result, LanguagePair? MissingPack, string? Error, bool CacheUpdated)>
        TranslateWithCacheOrEngineAsync(
            string text,
            AppLanguage source,
            AppLanguage target,
            CancellationToken token)
    {
        var key = new TranslationCacheKey(text, source.Code, target.Code);
        if (_cache.TryGet(key, out var hit))
            return (new TranslationResult(hit.Value, hit.EngineLabel, WasCacheHit: true, LatencyMs: 0), null, null, false);

        try
        {
            var result = await _engine.TranslateAsync(text, source, target, token).ConfigureAwait(false);
            _cache.Set(key, result.TranslatedText, result.EngineLabel);
            return (result, null, null, true);
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch (PackNotInstalledException pex)
        {
            return (null, pex.Pair, null, false);
        }
        catch (Exception ex)
        {
            return (null, null, ex.Message, false);
        }
    }

    private void SetField<T>(ref T field, T value, [CallerMemberName] string? name = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
            return;
        field = value;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
    }

    public void Dispose()
    {
        _debounceCts?.Cancel();
        _debounceCts?.Dispose();
        _translationCts?.Cancel();
        _translationCts?.Dispose();
        _toastCts?.Cancel();
        _toastCts?.Dispose();
        _cacheStore.Dispose();
    }
}
