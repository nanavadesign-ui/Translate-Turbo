import SwiftUI
import Translation
import TranslaterTurboCore

struct OnboardingView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let onFinish: () -> Void

    @State private var currentStep: Int = 0
    @State private var downloadConfig: TranslationSession.Configuration?
    @State private var downloadStatusNote: String?

    var body: some View {
        VStack(spacing: 0) {
            stepHeader
            Divider().opacity(0.4)

            Group {
                switch currentStep {
                case 0:
                    languagesStep
                case 1:
                    permissionsAndPacksStep
                default:
                    placementAndShortcutsStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.4)
            bottomBar
        }
        .frame(width: 580, height: 530)
        .background(Color(nsColor: .windowBackgroundColor))
        .task {
            await viewModel.refreshLanguageStatus()
        }
        .prepareTranslationTask(
            downloadConfig,
            onSuccess: {
                downloadConfig = nil
                downloadStatusNote = "Offline language pack downloaded."
                await viewModel.handlePackDownloadCompleted()
            },
            onFailure: { message in
                downloadConfig = nil
                downloadStatusNote = message
            }
        )
    }

    // MARK: - Top Stepper

    private var stepHeader: some View {
        HStack(spacing: 10) {
            stepChip(index: 0, title: "1. Languages")
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
            stepChip(index: 1, title: "2. Permissions & Packs")
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
            stepChip(index: 2, title: "3. Placement & Shortcuts")
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .background(Color.primary.opacity(0.025))
    }

    private func stepChip(index: Int, title: String) -> some View {
        let isActive = currentStep == index
        let isDone = currentStep > index
        return Button {
            currentStep = index
        } label: {
            HStack(spacing: 5) {
                if isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                }
                Text(title)
                    .font(.system(size: 12, weight: isActive ? .semibold : .medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isActive ? Color.accentColor.opacity(0.16) : Color.clear)
            .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 1: Languages

    private var languagesStep: some View {
        let nativeBinding = Binding<String>(
            get: { viewModel.settings.nativeLanguage.code },
            set: { code in
                viewModel.settings.nativeLanguage = AppLanguage(code: code)
                viewModel.applyLanguageProfileChange()
            }
        )

        let primaryBinding = Binding<String>(
            get: { viewModel.settings.primaryTargetLanguage.code },
            set: { code in
                viewModel.settings.primaryTargetLanguage = AppLanguage(code: code)
                viewModel.applyLanguageProfileChange()
            }
        )

        let secondaryBinding = Binding<String>(
            get: { viewModel.settings.secondaryTargetLanguage?.code ?? "" },
            set: { code in
                viewModel.settings.secondaryTargetLanguage = code.isEmpty ? nil : AppLanguage(code: code)
                viewModel.applyLanguageProfileChange()
            }
        )

        let native = viewModel.settings.nativeLanguage
        let primary = viewModel.settings.primaryTargetLanguage
        let secondary = viewModel.settings.secondaryTargetLanguage

        return VStack(spacing: 18) {
            VStack(spacing: 8) {
                BrandLogoView(size: 64)
                Text("Welcome to Translate Turbo")
                    .font(.system(size: 21, weight: .bold))
                Text("Pick your main language and the languages you translate into.\nYou can customize or switch anytime.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 18)

            VStack(spacing: 0) {
                pickerRow(title: "Your Main Language") {
                    Picker("", selection: nativeBinding) {
                        ForEach(viewModel.availableLanguages) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 210)
                }

                Divider().opacity(0.35)

                pickerRow(title: "Primary Target Language") {
                    Picker("", selection: primaryBinding) {
                        ForEach(viewModel.availableLanguages.filter { $0 != native }) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 210)
                }

                Divider().opacity(0.35)

                pickerRow(title: "Second Target (Optional)") {
                    Picker("", selection: secondaryBinding) {
                        Text("None (2-language mode)").tag("")
                        Divider()
                        ForEach(viewModel.availableLanguages.filter { $0 != native && $0 != primary }) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 210)
                }
            }
            .background(Color.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, 26)

            // Routing Preview Summary
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Smart Automatic Routing")
                        .font(.system(size: 12, weight: .semibold))
                    if let secondary {
                        Text("Foreign text → \(native.flag) \(native.shortBadge)   •   \(native.flag) \(native.shortBadge) → \(primary.flag) \(primary.shortBadge) + \(secondary.flag) \(secondary.shortBadge)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(primary.flag) \(primary.displayName) ↔ \(native.flag) \(native.displayName)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.accentColor.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.horizontal, 26)

            Spacer()
        }
    }

    // MARK: - Step 2: Permissions & Packs

    private var permissionsAndPacksStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Permissions & Offline Packs")
                        .font(.system(size: 18, weight: .bold))
                    Text("Enable global double-press ⌘C and ensure your selected offline language packs are ready.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                // Accessibility Card
                HStack(spacing: 12) {
                    Image(systemName: hotkeyMonitor.isAccessibilityTrusted ? "checkmark.shield.fill" : "hand.raised.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(hotkeyMonitor.isAccessibilityTrusted ? .green : .orange)
                        .frame(width: 30)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Global ⌘C + ⌘C Shortcut")
                            .font(.system(size: 13.5, weight: .semibold))
                        Text(
                            hotkeyMonitor.isAccessibilityTrusted
                                ? "Accessibility permission granted — works in any app."
                                : "Grant Accessibility access in System Settings so ⌘C + ⌘C triggers anywhere."
                        )
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if !hotkeyMonitor.isAccessibilityTrusted {
                        Button("Grant Access") {
                            hotkeyMonitor.requestAccessibilityPermission()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }

                    Button("Check") {
                        hotkeyMonitor.refreshAccessibilityState()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(14)
                .background(Color.primary.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Offline Language Packs Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Apple Offline Language Packs")
                            .font(.system(size: 13.5, weight: .semibold))
                        Spacer()
                        Button("Refresh") {
                            Task { await viewModel.refreshLanguageStatus() }
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11.5))
                    }

                    if let downloadStatusNote {
                        Text(downloadStatusNote)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 6) {
                        ForEach(viewModel.settings.trackedLanguagePairs) { pair in
                            let status = viewModel.packStatuses[pair]
                            HStack {
                                Text("\(pair.source.flag) \(pair.source.displayName) → \(pair.target.flag) \(pair.target.displayName)")
                                    .font(.system(size: 12.5))
                                Spacer()
                                packBadge(status: status, pair: pair)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(0.035))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .padding(14)
                .background(Color.primary.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
            .padding(24)
        }
    }

    // MARK: - Step 3: Placement & Shortcuts

    private var placementAndShortcutsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Window Placement & Shortcuts")
                        .font(.system(size: 18, weight: .bold))
                    Text("Keep the translator cleanly tucked beside your work so it never hides the text you are reading.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(WindowPlacementMode.allCases) { mode in
                        let isSelected = viewModel.settings.windowPlacement == mode
                        Button {
                            viewModel.settings.windowPlacement = mode
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Image(systemName: placementIcon(for: mode))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                                    Text(mode.shortTitle)
                                        .font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                Text(mode.subtitle)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                            .background(isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Keyboard Shortcuts")
                        .font(.system(size: 13, weight: .semibold))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        shortcutCard("⌘C + ⌘C", "Translate highlighted text")
                        shortcutCard("⌥Space", "Open translator manually")
                        shortcutCard("Tab", "Cycle target language")
                        shortcutCard("⌘D", "Toggle dual-language view")
                        shortcutCard("↵ (Enter)", "Copy translation & close")
                        shortcutCard("⌘↵", "Paste translation back")
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack {
            if currentStep > 0 {
                Button("Back") {
                    currentStep -= 1
                }
                .buttonStyle(.bordered)
            } else {
                Button("Skip Setup") {
                    completeOnboarding()
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if currentStep < 2 {
                Button("Continue") {
                    currentStep += 1
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Start Using Translate Turbo") {
                    completeOnboarding()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .background(Color.primary.opacity(0.025))
    }

    // MARK: - Helpers

    private func completeOnboarding() {
        viewModel.settings.hasCompletedOnboarding = true
        viewModel.applyLanguageProfileChange()
        onFinish()
    }

    private func pickerRow<Content: View>(title: String, @ViewBuilder picker: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            picker()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func packBadge(status: LanguagePackStatus?, pair: LanguagePair) -> some View {
        switch status {
        case .installed:
            Label("Installed", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11.5, weight: .medium))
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
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case nil:
            ProgressView().controlSize(.small)
        }
    }

    private func placementIcon(for mode: WindowPlacementMode) -> String {
        switch mode {
        case .smartSide: return "sidebar.right"
        case .topRight: return "rectangle.topright.inset.filled"
        case .topLeft: return "rectangle.topleft.inset.filled"
        case .center: return "macwindow"
        }
    }

    private func shortcutCard(_ key: String, _ label: String) -> some View {
        HStack(spacing: 8) {
            Text(key)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
