using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class AppSettingsTests
{
    [Fact]
    public void DefaultsAndPersistedOverridesRoundTripCorrectly()
    {
        var tempDir = Path.Combine(Path.GetTempPath(), $"TTSettings.{Guid.NewGuid():N}");
        Directory.CreateDirectory(tempDir);
        try
        {
            var path = Path.Combine(tempDir, "settings.json");
            var settings = new AppSettings(path);

            Assert.True(settings.KeepRunningInBackground);
            Assert.True(settings.StartAtLogin);
            Assert.True(settings.AllowOnlineFallback);
            Assert.Equal(400, settings.DoubleTapWindowMs);

            settings.NativeLanguage = AppLanguage.Russian;
            settings.PrimaryTargetLanguage = AppLanguage.German;
            settings.SecondaryTargetLanguage = AppLanguage.English;
            settings.KeepRunningInBackground = false;
            settings.DoubleTapWindowMs = 325;

            var reloaded = new AppSettings(path);
            Assert.Equal("ru", reloaded.NativeLanguage.Code);
            Assert.Equal("de", reloaded.PrimaryTargetLanguage.Code);
            Assert.Equal("en", reloaded.SecondaryTargetLanguage?.Code);
            Assert.False(reloaded.KeepRunningInBackground);
            Assert.Equal(325, reloaded.DoubleTapWindowMs);
        }
        finally
        {
            Directory.Delete(tempDir, recursive: true);
        }
    }
}
