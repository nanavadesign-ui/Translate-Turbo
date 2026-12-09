import Foundation
import Observation

@MainActor
@Observable
public final class AppSettings {
    private enum Keys {
        static let hasCompletedOnboarding = "TranslateTurbo.hasCompletedOnboarding"
        static let nativeLanguageCode = "TranslateTurbo.nativeLanguageCode"
        static let primaryTargetLanguageCode = "TranslateTurbo.primaryTargetLanguageCode"
        static let secondaryTargetLanguageCode = "TranslateTurbo.secondaryTargetLanguageCode"
        static let autoDualForShortNative = "TranslateTurbo.autoDualForShortNative"
        static let shortTextThreshold = "TranslateTurbo.shortTextThreshold"
        static let windowPlacement = "TranslateTurbo.windowPlacement.v2"
        static let quickTranslateStyle = "TranslateTurbo.quickTranslateStyle"
        static let enableDoubleCopy = "TranslaterTurbo.enableDoubleCopy"
        static let doubleTapWindowMs = "TranslaterTurbo.doubleTapWindowMs"
        static let speedMode = "TranslaterTurbo.speedMode"
        static let launchAtLogin = "TranslaterTurbo.launchAtLogin"
        static let keepRunningInBackground = "TranslateTurbo.keepRunningInBackground"
        static let enableOptionSpaceShortcut = "TranslaterTurbo.enableOptionSpaceShortcut"
        static let showInDock = "TranslateTurbo.showInDock"
        static let showSelectionTranslateIcon = "TranslateTurbo.showSelectionTranslateIcon"
    }

    private let defaults: UserDefaults

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    public var nativeLanguageCode: String {
        didSet { defaults.set(nativeLanguageCode, forKey: Keys.nativeLanguageCode) }
    }

    public var primaryTargetLanguageCode: String {
        didSet { defaults.set(primaryTargetLanguageCode, forKey: Keys.primaryTargetLanguageCode) }
    }

    public var secondaryTargetLanguageCode: String? {
        didSet {
            if let secondaryTargetLanguageCode {
                defaults.set(secondaryTargetLanguageCode, forKey: Keys.secondaryTargetLanguageCode)
            } else {
                defaults.removeObject(forKey: Keys.secondaryTargetLanguageCode)
            }
        }
    }

    public var autoDualForShortNative: Bool {
        didSet { defaults.set(autoDualForShortNative, forKey: Keys.autoDualForShortNative) }
    }

    public var shortTextThreshold: Int {
        didSet {
            let clamped = min(max(shortTextThreshold, 40), 300)
            if clamped != shortTextThreshold {
                shortTextThreshold = clamped
            }
            defaults.set(shortTextThreshold, forKey: Keys.shortTextThreshold)
        }
    }

    public var windowPlacement: WindowPlacementMode {
        didSet { defaults.set(windowPlacement.rawValue, forKey: Keys.windowPlacement) }
    }

    public var quickTranslateStyle: QuickTranslateStyle {
        didSet { defaults.set(quickTranslateStyle.rawValue, forKey: Keys.quickTranslateStyle) }
    }

    public var enableDoubleCopy: Bool {
        didSet { defaults.set(enableDoubleCopy, forKey: Keys.enableDoubleCopy) }
    }

    public var doubleTapWindowMs: Double {
        didSet {
            let clamped = min(max(doubleTapWindowMs, 250), 650)
            if clamped != doubleTapWindowMs {
                doubleTapWindowMs = clamped
            }
            defaults.set(doubleTapWindowMs, forKey: Keys.doubleTapWindowMs)
        }
    }

    public var speedMode: TranslationSpeedMode {
        didSet { defaults.set(speedMode.rawValue, forKey: Keys.speedMode) }
    }

    public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    public var keepRunningInBackground: Bool {
        didSet { defaults.set(keepRunningInBackground, forKey: Keys.keepRunningInBackground) }
    }

    public var enableOptionSpaceShortcut: Bool {
        didSet { defaults.set(enableOptionSpaceShortcut, forKey: Keys.enableOptionSpaceShortcut) }
    }

    public var showInDock: Bool {
        didSet { defaults.set(showInDock, forKey: Keys.showInDock) }
    }

    /// Shows a small translate icon next to text selected with the mouse (one-handed alternative to ⌘C + ⌘C).
    public var showSelectionTranslateIcon: Bool {
        didSet { defaults.set(showSelectionTranslateIcon, forKey: Keys.showSelectionTranslateIcon) }
    }

    public var nativeLanguage: AppLanguage {
        get { AppLanguage(code: nativeLanguageCode) }
        set {
            nativeLanguageCode = newValue.code
            if primaryTargetLanguageCode == newValue.code {
                primaryTargetLanguageCode = AppLanguage.suggestedPrimaryTarget(for: newValue).code
            }
            if secondaryTargetLanguageCode == newValue.code {
                secondaryTargetLanguageCode = nil
            }
        }
    }

    public var primaryTargetLanguage: AppLanguage {
        get {
            let candidate = AppLanguage(code: primaryTargetLanguageCode)
            return (candidate == nativeLanguage)
                ? AppLanguage.suggestedPrimaryTarget(for: nativeLanguage)
                : candidate
        }
        set {
            let resolved = (newValue == nativeLanguage)
                ? AppLanguage.suggestedPrimaryTarget(for: nativeLanguage)
                : newValue
            primaryTargetLanguageCode = resolved.code
            if secondaryTargetLanguageCode == resolved.code {
                secondaryTargetLanguageCode = nil
            }
        }
    }

    public var secondaryTargetLanguage: AppLanguage? {
        get {
            guard let secondaryTargetLanguageCode, !secondaryTargetLanguageCode.isEmpty else {
                return nil
            }
            let candidate = AppLanguage(code: secondaryTargetLanguageCode)
            guard candidate != nativeLanguage, candidate != primaryTargetLanguage else {
                return nil
            }
            return candidate
        }
        set {
            if let newValue, newValue != nativeLanguage, newValue != primaryTargetLanguage {
                secondaryTargetLanguageCode = newValue.code
            } else {
                secondaryTargetLanguageCode = nil
            }
        }
    }

    public var languageProfile: LanguageProfile {
        LanguageProfile(
            native: nativeLanguage,
            primaryTarget: primaryTargetLanguage,
            secondaryTarget: secondaryTargetLanguage
        )
    }

    public var preferredLanguages: [AppLanguage] {
        var list = [nativeLanguage, primaryTargetLanguage]
        if let sec = secondaryTargetLanguage, !list.contains(sec) {
            list.append(sec)
        }
        return list
    }

    public var trackedLanguagePairs: [LanguagePair] {
        let native = nativeLanguage
        let primary = primaryTargetLanguage
        var pairs = [
            LanguagePair(source: primary, target: native),
            LanguagePair(source: native, target: primary)
        ]
        if let secondary = secondaryTargetLanguage {
            pairs.append(LanguagePair(source: secondary, target: native))
            pairs.append(LanguagePair(source: native, target: secondary))
            pairs.append(LanguagePair(source: primary, target: secondary))
            pairs.append(LanguagePair(source: secondary, target: primary))
        }
        return pairs
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if defaults.object(forKey: Keys.hasCompletedOnboarding) != nil {
            self.hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        } else {
            self.hasCompletedOnboarding = false
        }

        let defaultNative = AppLanguage.suggestedNativeLanguage()
        let resolvedNativeCode: String
        if let storedNative = defaults.string(forKey: Keys.nativeLanguageCode), !storedNative.isEmpty {
            resolvedNativeCode = AppLanguage(code: storedNative).code
        } else {
            resolvedNativeCode = defaultNative.code
        }
        self.nativeLanguageCode = resolvedNativeCode

        let currentNative = AppLanguage(code: resolvedNativeCode)
        let resolvedPrimaryCode: String
        if let storedPrimary = defaults.string(forKey: Keys.primaryTargetLanguageCode),
           !storedPrimary.isEmpty,
           AppLanguage(code: storedPrimary) != currentNative {
            resolvedPrimaryCode = AppLanguage(code: storedPrimary).code
        } else {
            resolvedPrimaryCode = AppLanguage.suggestedPrimaryTarget(for: currentNative).code
        }
        self.primaryTargetLanguageCode = resolvedPrimaryCode

        if let storedSecondary = defaults.string(forKey: Keys.secondaryTargetLanguageCode),
           !storedSecondary.isEmpty {
            let candidate = AppLanguage(code: storedSecondary)
            if candidate != currentNative && candidate.code != resolvedPrimaryCode {
                self.secondaryTargetLanguageCode = candidate.code
            } else {
                self.secondaryTargetLanguageCode = nil
            }
        } else {
            self.secondaryTargetLanguageCode = nil
        }

        if defaults.object(forKey: Keys.autoDualForShortNative) != nil {
            self.autoDualForShortNative = defaults.bool(forKey: Keys.autoDualForShortNative)
        } else {
            self.autoDualForShortNative = true
        }

        let storedThreshold = defaults.integer(forKey: Keys.shortTextThreshold)
        self.shortTextThreshold = storedThreshold > 0 ? min(max(storedThreshold, 40), 300) : 120

        if let rawPlacement = defaults.string(forKey: Keys.windowPlacement),
           let mode = WindowPlacementMode(rawValue: rawPlacement) {
            self.windowPlacement = mode
        } else {
            self.windowPlacement = .nearSelection
        }

        if let rawStyle = defaults.string(forKey: Keys.quickTranslateStyle),
           let style = QuickTranslateStyle(rawValue: rawStyle) {
            self.quickTranslateStyle = style
        } else {
            self.quickTranslateStyle = .compactCard
        }

        if defaults.object(forKey: Keys.enableDoubleCopy) != nil {
            self.enableDoubleCopy = defaults.bool(forKey: Keys.enableDoubleCopy)
        } else {
            self.enableDoubleCopy = true
        }

        let storedWindow = defaults.double(forKey: Keys.doubleTapWindowMs)
        self.doubleTapWindowMs = storedWindow > 0 ? min(max(storedWindow, 250), 650) : 400

        if let rawSpeed = defaults.string(forKey: Keys.speedMode),
           let mode = TranslationSpeedMode(rawValue: rawSpeed) {
            self.speedMode = mode
        } else {
            self.speedMode = .turbo
        }

        if defaults.object(forKey: Keys.launchAtLogin) != nil {
            self.launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        } else {
            self.launchAtLogin = true
        }

        if defaults.object(forKey: Keys.keepRunningInBackground) != nil {
            self.keepRunningInBackground = defaults.bool(forKey: Keys.keepRunningInBackground)
        } else {
            self.keepRunningInBackground = true
        }

        if defaults.object(forKey: Keys.enableOptionSpaceShortcut) != nil {
            self.enableOptionSpaceShortcut = defaults.bool(forKey: Keys.enableOptionSpaceShortcut)
        } else {
            self.enableOptionSpaceShortcut = true
        }

        if defaults.object(forKey: Keys.showInDock) != nil {
            self.showInDock = defaults.bool(forKey: Keys.showInDock)
        } else {
            self.showInDock = true
        }

        if defaults.object(forKey: Keys.showSelectionTranslateIcon) != nil {
            self.showSelectionTranslateIcon = defaults.bool(forKey: Keys.showSelectionTranslateIcon)
        } else {
            self.showSelectionTranslateIcon = true
        }
    }
}
