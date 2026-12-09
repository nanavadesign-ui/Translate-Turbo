using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Services;

public sealed record LanguageProfile
{
    public AppLanguage Native { get; }
    public AppLanguage PrimaryTarget { get; }
    public AppLanguage? SecondaryTarget { get; }

    public LanguageProfile(AppLanguage native, AppLanguage primaryTarget, AppLanguage? secondaryTarget = null)
    {
        Native = native;
        PrimaryTarget = (primaryTarget.Code == native.Code)
            ? AppLanguage.SuggestedPrimaryTarget(native)
            : primaryTarget;

        SecondaryTarget = (secondaryTarget is not null
                           && secondaryTarget.Code != native.Code
                           && secondaryTarget.Code != PrimaryTarget.Code)
            ? secondaryTarget
            : null;
    }
}

public sealed record RouteDecision(
    AppLanguage Source,
    AppLanguage PrimaryTarget,
    AppLanguage? SecondaryTarget = null)
{
    public bool IsDualMode => SecondaryTarget is not null;
}

public sealed class LanguageRouter
{
    public RouteDecision Route(
        AppLanguage? detectedSource,
        int textLength,
        LanguageProfile profile,
        bool autoDualForShortNative,
        int shortTextThreshold,
        AppLanguage? manualTargetOverride = null,
        bool? manualDualOverride = null)
    {
        var source = detectedSource ?? profile.PrimaryTarget;

        if (manualDualOverride is { } forcedDual)
        {
            if (forcedDual)
            {
                var (primary, secondary) = DualTargets(source, profile);
                return new RouteDecision(source, primary, secondary);
            }

            var singleTarget = ResolveSingleTarget(source, profile, manualTargetOverride);
            return new RouteDecision(source, singleTarget);
        }

        if (manualTargetOverride is not null)
        {
            var target = manualTargetOverride.Code == source.Code
                ? DefaultSingleTarget(source, profile)
                : manualTargetOverride;
            return new RouteDecision(source, target);
        }

        if (source.Code == profile.Native.Code
            && profile.SecondaryTarget is { } sec
            && autoDualForShortNative
            && textLength > 0
            && textLength <= shortTextThreshold)
        {
            return new RouteDecision(source, profile.PrimaryTarget, sec);
        }

        return new RouteDecision(source, DefaultSingleTarget(source, profile));
    }

    public (AppLanguage Primary, AppLanguage Secondary) DualTargets(AppLanguage source, LanguageProfile profile)
    {
        if (source.Code == profile.Native.Code)
        {
            var second = profile.SecondaryTarget
                         ?? FallbackLanguage([profile.Native, profile.PrimaryTarget]);
            return (profile.PrimaryTarget, second);
        }

        var primary = profile.Native;
        AppLanguage candidateSecondary;
        if (profile.SecondaryTarget is { } sec && sec.Code != source.Code && sec.Code != primary.Code)
        {
            candidateSecondary = (source.Code == profile.PrimaryTarget.Code) ? sec : profile.PrimaryTarget;
        }
        else if (profile.PrimaryTarget.Code != source.Code && profile.PrimaryTarget.Code != primary.Code)
        {
            candidateSecondary = profile.PrimaryTarget;
        }
        else
        {
            candidateSecondary = FallbackLanguage([source, primary]);
        }

        return (primary, candidateSecondary);
    }

    public IReadOnlyList<AppLanguage> QuickSingleTargets(AppLanguage source, LanguageProfile profile)
    {
        var result = new List<AppLanguage>();
        void AppendIfDistinct(AppLanguage? lang)
        {
            if (lang is null || lang.Code == source.Code) return;
            if (result.All(x => x.Code != lang.Code))
                result.Add(lang);
        }

        if (source.Code == profile.Native.Code)
        {
            AppendIfDistinct(profile.PrimaryTarget);
            AppendIfDistinct(profile.SecondaryTarget);
        }
        else
        {
            AppendIfDistinct(profile.Native);
            AppendIfDistinct(profile.PrimaryTarget);
            AppendIfDistinct(profile.SecondaryTarget);
        }

        if (result.Count == 0)
            AppendIfDistinct(FallbackLanguage([source]));

        return result;
    }

    public AppLanguage NextQuickTarget(AppLanguage currentSource, AppLanguage currentTarget, LanguageProfile profile)
    {
        var candidates = QuickSingleTargets(currentSource, profile).ToList();
        if (candidates.Count < 2)
        {
            foreach (var fallback in new[] { profile.Native, profile.PrimaryTarget, AppLanguage.English, AppLanguage.Spanish, AppLanguage.German })
            {
                if (fallback.Code != currentSource.Code && candidates.All(x => x.Code != fallback.Code))
                    candidates.Add(fallback);
                if (candidates.Count >= 2)
                    break;
            }
        }

        if (candidates.Count == 0)
            return FallbackLanguage([currentSource]);

        var idx = candidates.FindIndex(x => x.Code == currentTarget.Code);
        return idx >= 0 ? candidates[(idx + 1) % candidates.Count] : candidates[0];
    }

    private static AppLanguage ResolveSingleTarget(AppLanguage source, LanguageProfile profile, AppLanguage? manualTarget) =>
        (manualTarget is not null && manualTarget.Code != source.Code)
            ? manualTarget
            : DefaultSingleTarget(source, profile);

    private static AppLanguage DefaultSingleTarget(AppLanguage source, LanguageProfile profile) =>
        source.Code == profile.Native.Code ? profile.PrimaryTarget : profile.Native;

    private static AppLanguage FallbackLanguage(IReadOnlyCollection<AppLanguage> excluded)
    {
        foreach (var candidate in new[] { AppLanguage.English, AppLanguage.Spanish, AppLanguage.German, AppLanguage.French, AppLanguage.Russian })
        {
            if (excluded.All(x => x.Code != candidate.Code))
                return candidate;
        }
        return AppLanguage.English;
    }
}
