import Foundation

/// User-configured language profile: primary native language plus up to two target languages.
public struct LanguageProfile: Equatable, Sendable {
    public let native: AppLanguage
    public let primaryTarget: AppLanguage
    public let secondaryTarget: AppLanguage?

    public init(
        native: AppLanguage,
        primaryTarget: AppLanguage,
        secondaryTarget: AppLanguage? = nil
    ) {
        self.native = native
        let resolvedPrimary = (primaryTarget == native)
            ? AppLanguage.suggestedPrimaryTarget(for: native)
            : primaryTarget
        self.primaryTarget = resolvedPrimary
        if let secondaryTarget,
           secondaryTarget != native,
           secondaryTarget != resolvedPrimary {
            self.secondaryTarget = secondaryTarget
        } else {
            self.secondaryTarget = nil
        }
    }
}

/// Output of smart language routing for a given input.
public struct RouteDecision: Equatable, Sendable {
    public let source: AppLanguage
    public let primaryTarget: AppLanguage
    public let secondaryTarget: AppLanguage?

    public var isDualMode: Bool {
        secondaryTarget != nil
    }

    public init(source: AppLanguage, primaryTarget: AppLanguage, secondaryTarget: AppLanguage? = nil) {
        self.source = source
        self.primaryTarget = primaryTarget
        self.secondaryTarget = secondaryTarget
    }
}

/// Routes detected source languages using the user's configured language profile.
public struct LanguageRouter: Sendable {
    public init() {}

    public func route(
        detectedSource: AppLanguage?,
        textLength: Int,
        profile: LanguageProfile,
        autoDualForShortNative: Bool,
        shortTextThreshold: Int,
        manualTargetOverride: AppLanguage? = nil,
        manualDualOverride: Bool? = nil
    ) -> RouteDecision {
        let source = detectedSource ?? profile.primaryTarget

        if let manualDualOverride {
            if manualDualOverride {
                let pair = dualTargets(for: source, profile: profile)
                return RouteDecision(source: source, primaryTarget: pair.primary, secondaryTarget: pair.secondary)
            } else {
                let target = resolveSingleTarget(
                    for: source,
                    profile: profile,
                    manualTargetOverride: manualTargetOverride
                )
                return RouteDecision(source: source, primaryTarget: target, secondaryTarget: nil)
            }
        }

        if let manualTargetOverride {
            let target = (manualTargetOverride == source)
                ? defaultSingleTarget(for: source, profile: profile)
                : manualTargetOverride
            return RouteDecision(source: source, primaryTarget: target, secondaryTarget: nil)
        }

        if source == profile.native,
           let secondary = profile.secondaryTarget,
           autoDualForShortNative,
           textLength > 0,
           textLength <= shortTextThreshold {
            return RouteDecision(source: source, primaryTarget: profile.primaryTarget, secondaryTarget: secondary)
        }

        return RouteDecision(
            source: source,
            primaryTarget: defaultSingleTarget(for: source, profile: profile),
            secondaryTarget: nil
        )
    }

    public func dualTargets(for source: AppLanguage, profile: LanguageProfile) -> (primary: AppLanguage, secondary: AppLanguage) {
        if source == profile.native {
            let second = profile.secondaryTarget
                ?? fallbackLanguage(excluding: [profile.native, profile.primaryTarget])
            return (profile.primaryTarget, second)
        }

        let primary = profile.native
        let candidateSecondary: AppLanguage
        if let sec = profile.secondaryTarget, sec != source, sec != primary {
            candidateSecondary = (source == profile.primaryTarget) ? sec : profile.primaryTarget
        } else if profile.primaryTarget != source, profile.primaryTarget != primary {
            candidateSecondary = profile.primaryTarget
        } else {
            candidateSecondary = fallbackLanguage(excluding: [source, primary])
        }
        return (primary, candidateSecondary)
    }

    public func quickSingleTargets(for source: AppLanguage, profile: LanguageProfile) -> [AppLanguage] {
        var result: [AppLanguage] = []
        func appendIfDistinct(_ lang: AppLanguage?) {
            guard let lang, lang != source, !result.contains(lang) else { return }
            result.append(lang)
        }

        if source == profile.native {
            appendIfDistinct(profile.primaryTarget)
            appendIfDistinct(profile.secondaryTarget)
        } else {
            appendIfDistinct(profile.native)
            appendIfDistinct(profile.primaryTarget)
            appendIfDistinct(profile.secondaryTarget)
        }

        if result.isEmpty {
            appendIfDistinct(fallbackLanguage(excluding: [source]))
        }
        return result
    }

    public func nextQuickTarget(
        currentSource: AppLanguage,
        currentTarget: AppLanguage,
        profile: LanguageProfile
    ) -> AppLanguage {
        var candidates = quickSingleTargets(for: currentSource, profile: profile)
        if candidates.count < 2 {
            for fallback in [profile.native, profile.primaryTarget, .english, .spanish, .german] {
                if fallback != currentSource && !candidates.contains(fallback) {
                    candidates.append(fallback)
                }
                if candidates.count >= 2 { break }
            }
        }
        guard !candidates.isEmpty else {
            return fallbackLanguage(excluding: [currentSource])
        }
        if let index = candidates.firstIndex(of: currentTarget) {
            return candidates[(index + 1) % candidates.count]
        }
        return candidates[0]
    }

    private func resolveSingleTarget(
        for source: AppLanguage,
        profile: LanguageProfile,
        manualTargetOverride: AppLanguage?
    ) -> AppLanguage {
        if let manualTargetOverride, manualTargetOverride != source {
            return manualTargetOverride
        }
        return defaultSingleTarget(for: source, profile: profile)
    }

    private func defaultSingleTarget(for source: AppLanguage, profile: LanguageProfile) -> AppLanguage {
        if source == profile.native {
            return profile.primaryTarget
        }
        return profile.native
    }

    private func fallbackLanguage(excluding excluded: [AppLanguage]) -> AppLanguage {
        for candidate in [AppLanguage.english, .spanish, .german, .french, .russian] {
            if !excluded.contains(candidate) {
                return candidate
            }
        }
        return AppLanguage(code: "en")
    }
}
