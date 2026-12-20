import AppKit
import SwiftUI
import Translation
import TranslaterTurboCore

struct SettingsView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let onOpenHistoryItem: (TranslationHistoryItem) -> Void
    let onOpenOnboarding: () -> Void
    let onDockVisibilityChanged: (Bool) -> Void

    @State private var downloadConfig: TranslationSession.Configuration?
    @State private var statusBanner: String?
    @State private var hoveredHistoryID: UUID?
    @State private var copiedHistoryID: UUID?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "slider.horizontal.3")
                }

            languagesTab
                .tabItem {
                    Label("Languages & Packs", systemImage: "globe")
                }

            historyTab
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
        }
        .padding(16)
        .frame(width: 560, height: 535)
        .tint(BrandTheme.accent(for: colorScheme))
        .task {
            await viewModel.refreshLanguageStatus()
        }
        .prepareTranslationTask(
            downloadConfig,
            onSuccess: {
                downloadConfig = nil
                statusBanner = "Language pack downloaded and ready for offline use."
                await viewModel.handlePackDownloadCompleted()
            },
            onFailure: { message in
                downloadConfig = nil
                statusBanner = message
            }
        )
    }

    private var generalTab: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    BrandLockupView(height: 18)
                    Spacer()
                    Text("v\(BrandTheme.appVersion) · Offline")
                        .font(.system(size: 11.5, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }

            Section("Shortcuts & placement") {
                Toggle(
                    "Translate on double-press ⌘C + ⌘C",
                    isOn: Binding(
                        get: { viewModel.settings.enableDoubleCopy },
                        set: { viewModel.settings.enableDoubleCopy = $0 }
                    )
                )

                HStack {
                    Text("Double-tap interval")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { viewModel.settings.doubleTapWindowMs },
                            set: { viewModel.settings.doubleTapWindowMs = $0 }
                        ),
                        in: 250...650,
                        step: 25
                    )
                    .frame(width: 170)
                    Text("\(Int(viewModel.settings.doubleTapWindowMs)) ms")
                        .font(.system(.body, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 58, alignment: .trailing)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Toggle(
                        "Show translate icon next to selected text",
                        isOn: Binding(
                            get: { viewModel.settings.showSelectionTranslateIcon },
                            set: { viewModel.settings.showSelectionTranslateIcon = $0 }
                        )
                    )
                    Text("Select text with the mouse, then click the small icon — no ⌘C needed. Works in apps that expose selected text to Accessibility.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle(
                    "Open empty translator with ⌥Space",
                    isOn: Binding(
                        get: { viewModel.settings.enableOptionSpaceShortcut },
                        set: { viewModel.settings.enableOptionSpaceShortcut = $0 }
                    )
                )

                Picker(
                    "Quick popup style",
                    selection: Binding(
                        get: { viewModel.settings.quickTranslateStyle },
                        set: { viewModel.settings.quickTranslateStyle = $0 }
                    )
                ) {
                    ForEach(QuickTranslateStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }

                Picker(
                    "Window position",
                    selection: Binding(
                        get: { viewModel.settings.windowPlacement },
                        set: { viewModel.settings.windowPlacement = $0 }
                    )
                ) {
                    ForEach(WindowPlacementMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("Accessibility permission") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(hotkeyMonitor.isAccessibilityTrusted ? Color.green : Color.orange)
                            .frame(width: 9, height: 9)
                        Text(
                            hotkeyMonitor.isAccessibilityTrusted
                                ? (hotkeyMonitor.isCaptureActive ? "Accessibility granted — ⌘C + ⌘C active" : "Accessibility granted — initializing...")
                                : "Accessibility permission required"
                        )
                        Spacer()
                        if !hotkeyMonitor.isAccessibilityTrusted {
                            Button("Open Settings") {
                                hotkeyMonitor.requestAccessibilityPermission()
                            }
                        }
                        Button("Check") {
                            hotkeyMonitor.refreshAccessibilityState()
                        }
                    }

                    if !hotkeyMonitor.isAccessibilityTrusted {
                        Text("If Translate Turbo was updated and already shows ON in Settings, toggle it off and back on.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("System") {
                Toggle(
                    "Show app icon in Dock",
                    isOn: Binding(
                        get: { viewModel.settings.showInDock },
                        set: { newValue in
                            viewModel.settings.showInDock = newValue
                            onDockVisibilityChanged(newValue)
                        }
                    )
                )

                VStack(alignment: .leading, spacing: 4) {
                    Toggle(
                        "Keep running in background on ⌘Q",
                        isOn: Binding(
                            get: { viewModel.settings.keepRunningInBackground },
                            set: { viewModel.settings.keepRunningInBackground = $0 }
                        )
                    )
                    Text("Hides windows and Dock indicator instead of quitting. Use the menu bar → Quit Completely to exit.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle(
                    "Start in background at login",
                    isOn: Binding(
                        get: { viewModel.settings.launchAtLogin },
                        set: { newValue in
                            viewModel.settings.launchAtLogin = newValue
                            updateLaunchAtLogin(enabled: newValue)
                        }
                    )
                )

                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("First-time setup wizard")
                    Spacer()
                    Button("Open Setup Guide...") {
                        onOpenOnboarding()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var languagesTab: some View {
        let native = viewModel.settings.nativeLanguage
        let primary = viewModel.settings.primaryTargetLanguage

        return Form {
            Section("Languages") {
                Picker(
                    "Your main language",
                    selection: Binding(
                        get: { viewModel.settings.nativeLanguage.code },
                        set: { code in
                            viewModel.settings.nativeLanguage = AppLanguage(code: code)
                            viewModel.applyLanguageProfileChange()
                        }
                    )
                ) {
                    ForEach(viewModel.availableLanguages) { lang in
                        Label {
                            Text(lang.displayName)
                        } icon: {
                            Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
                        }
                        .tag(lang.code)
                    }
                }

                Picker(
                    "Primary target language",
                    selection: Binding(
                        get: { viewModel.settings.primaryTargetLanguage.code },
                        set: { code in
                            viewModel.settings.primaryTargetLanguage = AppLanguage(code: code)
                            viewModel.applyLanguageProfileChange()
                        }
                    )
                ) {
                    ForEach(viewModel.availableLanguages.filter { $0 != native }) { lang in
                        Label {
                            Text(lang.displayName)
                        } icon: {
                            Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
                        }
                        .tag(lang.code)
                    }
                }

                Picker(
                    "Second target (optional)",
                    selection: Binding(
                        get: { viewModel.settings.secondaryTargetLanguage?.code ?? "" },
                        set: { code in
                            viewModel.settings.secondaryTargetLanguage = code.isEmpty ? nil : AppLanguage(code: code)
                            viewModel.applyLanguageProfileChange()
                        }
                    )
                ) {
                    Text("None (2-language mode)").tag("")
                    Divider()
                    ForEach(viewModel.availableLanguages.filter { $0 != native && $0 != primary }) { lang in
                        Label {
                            Text(lang.displayName)
                        } icon: {
                            Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
                        }
                        .tag(lang.code)
                    }
                }

                if viewModel.settings.secondaryTargetLanguage != nil {
                    Toggle(
                        "Auto-show both targets for short phrases",
                        isOn: Binding(
                            get: { viewModel.settings.autoDualForShortNative },
                            set: { viewModel.settings.autoDualForShortNative = $0 }
                        )
                    )

                    if viewModel.settings.autoDualForShortNative {
                        Stepper(
                            value: Binding(
                                get: { viewModel.settings.shortTextThreshold },
                                set: { viewModel.settings.shortTextThreshold = $0 }
                            ),
                            in: 40...300,
                            step: 20
                        ) {
                            HStack {
                                Text("Short text threshold")
                                Spacer()
                                Text("\(viewModel.settings.shortTextThreshold) chars")
                                    .font(.system(.body, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Picker(
                    "Apple Translation strategy",
                    selection: Binding(
                        get: { viewModel.settings.speedMode },
                        set: { viewModel.settings.speedMode = $0 }
                    )
                ) {
                    ForEach(TranslationSpeedMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("Offline language packs") {
                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ForEach(viewModel.settings.trackedLanguagePairs) { pair in
                    let status = viewModel.packStatuses[pair]
                    HStack {
                        HStack(spacing: 6) {
                            LanguageFlagIcon(language: pair.source, width: 16, height: 11.5)
                            Text(pair.source.shortBadge)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                            LanguageFlagIcon(language: pair.target, width: 16, height: 11.5)
                            Text(pair.target.shortBadge)
                        }
                        .font(.system(.body, design: .monospaced))
                        Spacer()
                        packStatusView(status: status, pair: pair)
                    }
                }

                HStack {
                    Spacer()
                    Button("Refresh Status") {
                        Task {
                            await viewModel.refreshLanguageStatus()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var historyTab: some View {
        VStack(spacing: 10) {
            if viewModel.history.items.isEmpty {
                ContentUnavailableView(
                    "No History Yet",
                    systemImage: "clock",
                    description: Text("Translated phrases will appear here automatically.")
                )
            } else {
                List {
                    ForEach(viewModel.history.items) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                LanguageFlagIcon(language: item.sourceLanguage, width: 14, height: 10)
                                Text(item.sourceLanguage.shortBadge)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                                LanguageFlagIcon(language: item.primaryTarget, width: 14, height: 10)
                                Text(item.primaryTarget.shortBadge)
                                if let secondary = item.secondaryTarget {
                                    Text("+")
                                        .foregroundStyle(.tertiary)
                                    LanguageFlagIcon(language: secondary, width: 14, height: 10)
                                    Text(secondary.shortBadge)
                                }
                                Spacer()
                                if hoveredHistoryID == item.id || copiedHistoryID == item.id {
                                    PanelIconButton(
                                        systemName: copiedHistoryID == item.id ? "checkmark" : "doc.on.doc",
                                        iconSize: 10,
                                        frameSize: 20,
                                        isActive: copiedHistoryID == item.id,
                                        activeColor: .green,
                                        accessibilityLabel: "Copy translation",
                                        helpText: "Copy translation"
                                    ) {
                                        let pb = NSPasteboard.general
                                        pb.clearContents()
                                        pb.setString(item.primaryTranslation, forType: .string)
                                        copiedHistoryID = item.id
                                        Task { @MainActor in
                                            try? await Task.sleep(for: .milliseconds(1000))
                                            if copiedHistoryID == item.id { copiedHistoryID = nil }
                                        }
                                    }
                                } else {
                                    Text(item.timestamp, style: .time)
                                        .font(.caption2)
                                        .monospacedDigit()
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            Text(item.sourceText)
                                .lineLimit(1)
                                .font(.system(size: 13, weight: .medium))
                            Text(item.primaryTranslation)
                                .lineLimit(1)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            if inside { hoveredHistoryID = item.id }
                            else if hoveredHistoryID == item.id { hoveredHistoryID = nil }
                        }
                        .onTapGesture {
                            onOpenHistoryItem(item)
                        }
                    }
                }

                HStack {
                    Text("Saved: \(viewModel.history.items.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear History", role: .destructive) {
                        viewModel.history.clear()
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func packStatusView(status: LanguagePackStatus?, pair: LanguagePair) -> some View {
        switch status {
        case .installed:
            Label("Installed", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        case .needsDownload:
            Button("Download") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        case .unsupported:
            Text("Unavailable")
                .font(.caption)
                .foregroundStyle(.secondary)
        case nil:
            ProgressView().controlSize(.small)
        }
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        do {
            try LaunchAgentManager.setEnabled(enabled)
            statusBanner = enabled
                ? "Background login agent enabled (~Library/LaunchAgents)."
                : "Background login agent disabled."
        } catch {
            statusBanner = error.localizedDescription
        }
    }
}
