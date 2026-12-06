import Foundation
import Observation

@MainActor
@Observable
public final class AppSettings {
    private enum Keys {
        static let enableDoubleCopy = "TranslaterTurbo.enableDoubleCopy"
        static let doubleTapWindowMs = "TranslaterTurbo.doubleTapWindowMs"
        static let defaultRussianTargetCode = "TranslaterTurbo.defaultRussianTargetCode"
        static let autoDualForShortRussian = "TranslaterTurbo.autoDualForShortRussian"
        static let shortTextThreshold = "TranslaterTurbo.shortTextThreshold"
        static let speedMode = "TranslaterTurbo.speedMode"
        static let launchAtLogin = "TranslaterTurbo.launchAtLogin"
        static let enableOptionSpaceShortcut = "TranslaterTurbo.enableOptionSpaceShortcut"
    }

    private let defaults: UserDefaults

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

    public var defaultRussianTargetCode: String {
        didSet { defaults.set(defaultRussianTargetCode, forKey: Keys.defaultRussianTargetCode) }
    }

    public var autoDualForShortRussian: Bool {
        didSet { defaults.set(autoDualForShortRussian, forKey: Keys.autoDualForShortRussian) }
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

    public var speedMode: TranslationSpeedMode {
        didSet { defaults.set(speedMode.rawValue, forKey: Keys.speedMode) }
    }

    public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    public var enableOptionSpaceShortcut: Bool {
        didSet { defaults.set(enableOptionSpaceShortcut, forKey: Keys.enableOptionSpaceShortcut) }
    }

    public var preferredRussianTarget: AppLanguage {
        get {
            let lang = AppLanguage(code: defaultRussianTargetCode)
            return (lang == .english) ? .english : .german
        }
        set {
            defaultRussianTargetCode = (newValue == .english) ? "en" : "de"
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if defaults.object(forKey: Keys.enableDoubleCopy) != nil {
            self.enableDoubleCopy = defaults.bool(forKey: Keys.enableDoubleCopy)
        } else {
            self.enableDoubleCopy = true
        }

        let storedWindow = defaults.double(forKey: Keys.doubleTapWindowMs)
        self.doubleTapWindowMs = storedWindow > 0 ? min(max(storedWindow, 250), 650) : 400

        let storedTarget = defaults.string(forKey: Keys.defaultRussianTargetCode)
        self.defaultRussianTargetCode = (storedTarget == "en") ? "en" : "de"

        if defaults.object(forKey: Keys.autoDualForShortRussian) != nil {
            self.autoDualForShortRussian = defaults.bool(forKey: Keys.autoDualForShortRussian)
        } else {
            self.autoDualForShortRussian = true
        }

        let storedThreshold = defaults.integer(forKey: Keys.shortTextThreshold)
        self.shortTextThreshold = storedThreshold > 0 ? min(max(storedThreshold, 40), 300) : 120

        if let rawSpeed = defaults.string(forKey: Keys.speedMode),
           let mode = TranslationSpeedMode(rawValue: rawSpeed) {
            self.speedMode = mode
        } else {
            self.speedMode = .turbo
        }

        if defaults.object(forKey: Keys.launchAtLogin) != nil {
            self.launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        } else {
            self.launchAtLogin = false
        }

        if defaults.object(forKey: Keys.enableOptionSpaceShortcut) != nil {
            self.enableOptionSpaceShortcut = defaults.bool(forKey: Keys.enableOptionSpaceShortcut)
        } else {
            self.enableOptionSpaceShortcut = true
        }
    }
}
