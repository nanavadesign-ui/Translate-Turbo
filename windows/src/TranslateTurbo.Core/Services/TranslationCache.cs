using System.Text.Json;

namespace TranslateTurbo.Core.Services;

public sealed record TranslationCacheKey(string Text, string SourceCode, string TargetCode);

public sealed record TranslationCacheEntry(TranslationCacheKey Key, string Value, string EngineLabel);

public sealed class TranslationCache
{
    private readonly Dictionary<TranslationCacheKey, (string Value, string EngineLabel)> _storage = new();
    private readonly LinkedList<TranslationCacheKey> _lruOrder = new();
    private readonly object _lock = new();

    public int Capacity { get; }

    public TranslationCache(int capacity = 500)
    {
        Capacity = Math.Max(1, capacity);
    }

    public int Count
    {
        get
        {
            lock (_lock)
                return _storage.Count;
        }
    }

    public bool TryGet(TranslationCacheKey key, out (string Value, string EngineLabel) hit)
    {
        lock (_lock)
        {
            if (_storage.TryGetValue(key, out hit))
            {
                TouchUnsafe(key);
                return true;
            }
            return false;
        }
    }

    public void Set(TranslationCacheKey key, string value, string engineLabel)
    {
        lock (_lock)
        {
            _storage[key] = (value, engineLabel);
            TouchUnsafe(key);
            while (_lruOrder.Count > Capacity && _lruOrder.First is { } oldest)
            {
                _lruOrder.RemoveFirst();
                _storage.Remove(oldest.Value);
            }
        }
    }

    public void Clear()
    {
        lock (_lock)
        {
            _storage.Clear();
            _lruOrder.Clear();
        }
    }

    public List<TranslationCacheEntry> ExportEntries()
    {
        lock (_lock)
        {
            var list = new List<TranslationCacheEntry>(_lruOrder.Count);
            foreach (var key in _lruOrder)
            {
                if (_storage.TryGetValue(key, out var item))
                    list.Add(new TranslationCacheEntry(key, item.Value, item.EngineLabel));
            }
            return list;
        }
    }

    public void ImportEntries(IEnumerable<TranslationCacheEntry> entries)
    {
        lock (_lock)
        {
            _storage.Clear();
            _lruOrder.Clear();
            foreach (var entry in entries)
            {
                _storage[entry.Key] = (entry.Value, entry.EngineLabel);
                TouchUnsafe(entry.Key);
                while (_lruOrder.Count > Capacity && _lruOrder.First is { } oldest)
                {
                    _lruOrder.RemoveFirst();
                    _storage.Remove(oldest.Value);
                }
            }
        }
    }

    private void TouchUnsafe(TranslationCacheKey key)
    {
        var node = _lruOrder.Find(key);
        if (node is not null)
            _lruOrder.Remove(node);
        _lruOrder.AddLast(key);
    }
}

public sealed class TranslationCacheDiskStore : IDisposable
{
    private readonly object _timerLock = new();
    private CancellationTokenSource? _pendingCts;

    public string FilePath { get; }
    public int MaxEntryCharacterCount { get; }
    public int DebounceMilliseconds { get; }

    public TranslationCacheDiskStore(
        string? filePath = null,
        int maxEntryCharacterCount = 2000,
        int debounceMilliseconds = 350)
    {
        FilePath = filePath ?? GetDefaultPath();
        MaxEntryCharacterCount = Math.Max(1, maxEntryCharacterCount);
        DebounceMilliseconds = Math.Max(0, debounceMilliseconds);
    }

    public static string GetDefaultPath()
    {
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "TranslateTurbo");
        return Path.Combine(dir, "translation-cache-v1.json");
    }

    public List<TranslationCacheEntry> Load()
    {
        try
        {
            if (File.Exists(FilePath))
            {
                var json = File.ReadAllText(FilePath);
                return JsonSerializer.Deserialize<List<TranslationCacheEntry>>(json) ?? [];
            }
        }
        catch
        {
            // Ignore malformed cache file
        }
        return [];
    }

    public void ScheduleSave(IEnumerable<TranslationCacheEntry> entries)
    {
        var filtered = FilterEntries(entries);
        CancellationToken token;

        lock (_timerLock)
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
                if (DebounceMilliseconds > 0)
                    await Task.Delay(DebounceMilliseconds, token).ConfigureAwait(false);
                if (!token.IsCancellationRequested)
                    WriteAtomically(filtered);
            }
            catch (OperationCanceledException)
            {
                // Superseded by newer save
            }
        }, token);
    }

    public void Flush(IEnumerable<TranslationCacheEntry> entries)
    {
        lock (_timerLock)
        {
            _pendingCts?.Cancel();
            _pendingCts?.Dispose();
            _pendingCts = null;
        }
        WriteAtomically(FilterEntries(entries));
    }

    public void Dispose()
    {
        lock (_timerLock)
        {
            _pendingCts?.Cancel();
            _pendingCts?.Dispose();
            _pendingCts = null;
        }
    }

    private List<TranslationCacheEntry> FilterEntries(IEnumerable<TranslationCacheEntry> entries) =>
        entries
            .Where(e => e.Key.Text.Length <= MaxEntryCharacterCount && e.Value.Length <= MaxEntryCharacterCount)
            .ToList();

    private void WriteAtomically(List<TranslationCacheEntry> entries)
    {
        try
        {
            var dir = Path.GetDirectoryName(FilePath);
            if (!string.IsNullOrEmpty(dir))
                Directory.CreateDirectory(dir);
            var tmpPath = FilePath + ".tmp";
            var json = JsonSerializer.Serialize(entries);
            File.WriteAllText(tmpPath, json);
            File.Move(tmpPath, FilePath, overwrite: true);
        }
        catch
        {
            // Non-fatal cache write error
        }
    }
}
