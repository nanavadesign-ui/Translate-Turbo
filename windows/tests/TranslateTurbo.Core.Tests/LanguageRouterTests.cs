using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class LanguageRouterTests
{
    private readonly LanguageRouter _router = new();

    [Fact]
    public void ShortNativeTextAutoRoutesToDualTargets()
    {
        var profile = new LanguageProfile(AppLanguage.Russian, AppLanguage.German, AppLanguage.English);
        var decision = _router.Route(
            AppLanguage.Russian,
            textLength: 24,
            profile: profile,
            autoDualForShortNative: true,
            shortTextThreshold: 120);

        Assert.Equal("ru", decision.Source.Code);
        Assert.Equal("de", decision.PrimaryTarget.Code);
        Assert.Equal("en", decision.SecondaryTarget?.Code);
        Assert.True(decision.IsDualMode);
    }

    [Fact]
    public void LongNativeTextAndForeignTextRouteToSingleTarget()
    {
        var profile = new LanguageProfile(AppLanguage.Russian, AppLanguage.German, AppLanguage.English);

        var longNative = _router.Route(AppLanguage.Russian, 240, profile, true, 120);
        Assert.False(longNative.IsDualMode);
        Assert.Equal("de", longNative.PrimaryTarget.Code);

        var foreign = _router.Route(AppLanguage.German, 20, profile, true, 120);
        Assert.False(foreign.IsDualMode);
        Assert.Equal("ru", foreign.PrimaryTarget.Code);
    }

    [Fact]
    public void QuickTargetCyclingRotatesAcrossProfile()
    {
        var profile = new LanguageProfile(AppLanguage.English, AppLanguage.German, AppLanguage.Spanish);
        var next = _router.NextQuickTarget(AppLanguage.English, AppLanguage.German, profile);
        Assert.Equal("es", next.Code);
        var wrapped = _router.NextQuickTarget(AppLanguage.English, AppLanguage.Spanish, profile);
        Assert.Equal("de", wrapped.Code);
    }
}
