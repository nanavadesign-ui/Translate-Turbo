import Foundation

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

/// Routes detected source languages to the optimal single or dual target languages.
public struct LanguageRouter: Sendable {
    public init() {}

    public func route(
        detectedSource: AppLanguage?,
        textLength: Int,
        preferredRussianTarget: AppLanguage,
        autoDualForShortRussian: Bool,
        shortTextThreshold: Int,
        manualTargetOverride: AppLanguage? = nil,
        manualDualOverride: Bool? = nil
    ) -> RouteDecision {
        let source = detectedSource ?? .english
        let safeRussianTarget = (preferredRussianTarget == .russian) ? .german : preferredRussianTarget

        if let manualDualOverride {
            if manualDualOverride {
                let pair = dualTargets(for: source)
                return RouteDecision(source: source, primaryTarget: pair.primary, secondaryTarget: pair.secondary)
            } else {
                let target = resolveSingleTarget(
                    for: source,
                    preferredRussianTarget: safeRussianTarget,
                    manualTargetOverride: manualTargetOverride
                )
                return RouteDecision(source: source, primaryTarget: target, secondaryTarget: nil)
            }
        }

        if let manualTargetOverride {
            let target = (manualTargetOverride == source)
                ? defaultSingleTarget(for: source, preferredRussianTarget: safeRussianTarget)
                : manualTargetOverride
            return RouteDecision(source: source, primaryTarget: target, secondaryTarget: nil)
        }

        if source == .russian {
            if autoDualForShortRussian && textLength > 0 && textLength <= shortTextThreshold {
                return RouteDecision(source: .russian, primaryTarget: .german, secondaryTarget: .english)
            }
            return RouteDecision(source: .russian, primaryTarget: safeRussianTarget, secondaryTarget: nil)
        }

        return RouteDecision(
            source: source,
            primaryTarget: defaultSingleTarget(for: source, preferredRussianTarget: safeRussianTarget),
            secondaryTarget: nil
        )
    }

    public func dualTargets(for source: AppLanguage) -> (primary: AppLanguage, secondary: AppLanguage) {
        switch source {
        case .russian:
            return (.german, .english)
        case .german:
            return (.russian, .english)
        case .english:
            return (.russian, .german)
        default:
            return (.russian, .english)
        }
    }

    public func nextQuickTarget(currentSource: AppLanguage, currentTarget: AppLanguage) -> AppLanguage {
        switch currentSource {
        case .russian:
            return (currentTarget == .german) ? .english : .german
        case .german:
            return (currentTarget == .russian) ? .english : .russian
        case .english:
            return (currentTarget == .russian) ? .german : .russian
        default:
            return (currentTarget == .russian) ? .english : .russian
        }
    }

    public func quickSingleTargets(for source: AppLanguage) -> [AppLanguage] {
        switch source {
        case .russian:
            return [.german, .english]
        case .german:
            return [.russian, .english]
        case .english:
            return [.russian, .german]
        default:
            return [.russian, .english, .german]
        }
    }

    private func resolveSingleTarget(
        for source: AppLanguage,
        preferredRussianTarget: AppLanguage,
        manualTargetOverride: AppLanguage?
    ) -> AppLanguage {
        if let manualTargetOverride, manualTargetOverride != source {
            return manualTargetOverride
        }
        return defaultSingleTarget(for: source, preferredRussianTarget: preferredRussianTarget)
    }

    private func defaultSingleTarget(for source: AppLanguage, preferredRussianTarget: AppLanguage) -> AppLanguage {
        switch source {
        case .russian:
            return preferredRussianTarget
        case .german, .english:
            return .russian
        default:
            return .russian
        }
    }
}
