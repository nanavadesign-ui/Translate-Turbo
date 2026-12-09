using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class LanguageDetectorTests
{
    private readonly LanguageDetector _detector = new();

    [Fact]
    public void DetectsRussianGermanEnglishSpanishJapanese()
    {
        Assert.Equal("ru", _detector.DetectLanguage("Привет, как дела?")?.Code);
        Assert.Equal("de", _detector.DetectLanguage("Das ist eine schöne Lösung für die Straße.")?.Code);
        Assert.Equal("en", _detector.DetectLanguage("This is a fast offline translator for Windows.", [AppLanguage.Russian, AppLanguage.English])?.Code);
        Assert.Equal("es", _detector.DetectLanguage("¡Hola! ¿Cómo estás hoy?", [AppLanguage.English, AppLanguage.Spanish])?.Code);
        Assert.Equal("ja", _detector.DetectLanguage("こんにちは世界")?.Code);
    }

    [Fact]
    public void EmptyOrSymbolsReturnNull()
    {
        Assert.Null(_detector.DetectLanguage("   "));
        Assert.Null(_detector.DetectLanguage("12345 !@#"));
    }
}
