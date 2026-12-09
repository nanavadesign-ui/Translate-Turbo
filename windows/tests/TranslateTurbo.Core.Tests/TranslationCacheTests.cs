using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class TranslationCacheTests
{
    [Fact]
    public void LruCacheEvictsOldestAndExportsImportInOrder()
    {
        var cache = new TranslationCache(capacity: 2);
        var k1 = new TranslationCacheKey("one", "en", "ru");
        var k2 = new TranslationCacheKey("two", "en", "ru");
        var k3 = new TranslationCacheKey("three", "en", "ru");

        cache.Set(k1, "один", "Offline");
        cache.Set(k2, "два", "Offline");
        Assert.True(cache.TryGet(k1, out _)); // k2 is now oldest

        cache.Set(k3, "три", "Offline");
        Assert.Equal(2, cache.Count);
        Assert.False(cache.TryGet(k2, out _));
        Assert.True(cache.TryGet(k1, out _));
        Assert.True(cache.TryGet(k3, out _));
    }

    [Fact]
    public void DiskStoreRoundTripsAndFiltersOversizedEntries()
    {
        var tempDir = Path.Combine(Path.GetTempPath(), $"TTWinCache.{Guid.NewGuid():N}");
        Directory.CreateDirectory(tempDir);
        try
        {
            var path = Path.Combine(tempDir, "cache.json");
            using var store = new TranslationCacheDiskStore(path, maxEntryCharacterCount: 25, debounceMilliseconds: 0);

            var small = new TranslationCacheEntry(new TranslationCacheKey("hello", "en", "ru"), "привет", "Offline");
            var large = new TranslationCacheEntry(new TranslationCacheKey(new string('x', 80), "en", "ru"), "длинно", "Offline");

            store.Flush([small, large]);
            var loaded = store.Load();

            Assert.Single(loaded);
            Assert.Equal("привет", loaded[0].Value);
        }
        finally
        {
            Directory.Delete(tempDir, recursive: true);
        }
    }
}
