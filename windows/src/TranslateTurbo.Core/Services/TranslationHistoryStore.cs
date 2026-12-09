using System.Text.Json;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Services;

public sealed class TranslationHistoryStore
{
    private readonly string _filePath;
    private readonly int _maxItems;
    private readonly List<TranslationHistoryItem> _items = [];
    private readonly object _lock = new();
    private CancellationTokenSource? _pendingCts;

    public TranslationHistoryStore(string? filePath = null, int maxItems = 30)
    {
        _filePath = filePath ?? GetDefaultPath();
        _maxItems = Math.Max(1, maxItems);
        Load();
    }

    public static string GetDefaultPath()
    {
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            "TranslateTurbo");
        return Path.Combine(dir, "history-v1.json");
    }

    public IReadOnlyList<TranslationHistoryItem> Items
    {
        get
        {
            lock (_lock)
                return _items.ToList();
        }
    }

    public void Add(
        string sourceText,
        AppLanguage sourceLanguage,
        AppLanguage primaryTarget,
        string primaryTranslation,
        AppLanguage? secondaryTarget = null,
        string? secondaryTranslation = null)
    {
        var trimmedSource = sourceText.Trim();
        var trimmedPrimary = primaryTranslation.Trim();
        if (string.IsNullOrEmpty(trimmedSource) || string.IsNullOrEmpty(trimmedPrimary))
            return;

        var newItem = new TranslationHistoryItem(
            Guid.NewGuid(),
            DateTimeOffset.UtcNow,
            trimmedSource,
            sourceLanguage.Code,
            primaryTarget.Code,
            trimmedPrimary,
            secondaryTarget?.Code,
            secondaryTranslation?.Trim());

        List<TranslationHistoryItem> snapshot;
        lock (_lock)
        {
            _items.RemoveAll(existing =>
                existing.SourceText == newItem.SourceText &&
                existing.SourceCode == newItem.SourceCode &&
                existing.PrimaryTargetCode == newItem.PrimaryTargetCode &&
                existing.SecondaryTargetCode == newItem.SecondaryTargetCode);

            _items.Insert(0, newItem);
            if (_items.Count > _maxItems)
                _items.RemoveRange(_maxItems, _items.Count - _maxItems);
            snapshot = _items.ToList();
        }

        ScheduleSave(snapshot);
    }

    public void Remove(Guid id)
    {
        List<TranslationHistoryItem> snapshot;
        lock (_lock)
        {
            _items.RemoveAll(x => x.Id == id);
            snapshot = _items.ToList();
        }
        ScheduleSave(snapshot);
    }

    public void Clear()
    {
        lock (_lock)
            _items.Clear();
        Flush();
    }

    public void Flush()
    {
        List<TranslationHistoryItem> snapshot;
        lock (_lock)
        {
            _pendingCts?.Cancel();
            _pendingCts?.Dispose();
            _pendingCts = null;
            snapshot = _items.ToList();
        }
        WriteAtomically(snapshot);
    }

    private void Load()
    {
        try
        {
            if (File.Exists(_filePath))
            {
                var json = File.ReadAllText(_filePath);
                var decoded = JsonSerializer.Deserialize<List<TranslationHistoryItem>>(json);
                if (decoded is not null)
                {
                    lock (_lock)
                    {
                        _items.Clear();
                        _items.AddRange(decoded.Take(_maxItems));
                    }
                }
            }
        }
        catch
        {
            // Ignore corrupt history file
        }
    }

    private void ScheduleSave(List<TranslationHistoryItem> snapshot)
    {
        CancellationToken token;
        lock (_lock)
        {
            _pendingCts?.Cancel();
            _pendingCts?.Dispose();
            _pendingCts = new CancellationTokenSource();
            token = _pendingCts.Token;
        }

        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(120, token).ConfigureAwait(false);
                if (!token.IsCancellationRequested)
                    WriteAtomically(snapshot);
            }
            catch (OperationCanceledException)
            {
                // Replaced by newer save
            }
        }, token);
    }

    private void WriteAtomically(List<TranslationHistoryItem> snapshot)
    {
        try
        {
            var dir = Path.GetDirectoryName(_filePath);
            if (!string.IsNullOrEmpty(dir))
                Directory.CreateDirectory(dir);
            var tmp = _filePath + ".tmp";
            File.WriteAllText(tmp, JsonSerializer.Serialize(snapshot));
            File.Move(tmp, _filePath, overwrite: true);
        }
        catch
        {
            // Ignore non-fatal write error
        }
    }
}
