import Foundation

/// Decides which apps get the "copy" fallback for reading the user's selection.
///
/// Most apps hand their selected text to the Accessibility API. Browsers (page content is not part of
/// their accessibility tree unless a special mode is on) and a few custom-drawn apps do not, so for
/// those — and only those — the selection is read by briefly sending ⌘C and restoring the clipboard.
/// The list is deliberately an allowlist: ⌘C after every mouse drag would be wrong in editors,
/// design tools or Finder.
public enum SelectionFallbackPolicy {
    public static let copyFallbackBundleIdentifiers: Set<String> = [
        // Chromium family
        "com.google.Chrome",
        "com.google.Chrome.beta",
        "com.google.Chrome.dev",
        "com.google.Chrome.canary",
        "org.chromium.Chromium",
        "com.brave.Browser",
        "com.brave.Browser.beta",
        "com.brave.Browser.nightly",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Canary",
        "com.operasoftware.Opera",
        "com.operasoftware.OperaGX",
        "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser",
        "company.thebrowser.dia",
        "ru.yandex.desktop.yandex-browser",
        // WebKit (Accessibility is tried first, so this only matters if Safari exposes nothing)
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        // Gecko
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "org.mozilla.nightly",
        "app.zen-browser.zen",
        // Custom-drawn text that is not exposed to Accessibility
        "ru.keepcoder.Telegram"
    ]

    public static func usesCopyFallback(bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier else { return false }
        return copyFallbackBundleIdentifiers.contains(bundleIdentifier)
    }
}
