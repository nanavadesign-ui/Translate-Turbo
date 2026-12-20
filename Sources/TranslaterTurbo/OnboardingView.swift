import AppKit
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
    @Environment(\.colorScheme) private var colorScheme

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
            .animation(.easeOut(duration: 0.16), value: currentStep)

            Divider().opacity(0.4)
            bottomBar
        }
        .frame(width: 610, height: 555)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(BrandTheme.accent(for: colorScheme))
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

    // MARK: - Top Underline Tabs

    private var stepHeader: some View {
        HStack(spacing: 22) {
            stepTab(index: 0, title: "Languages")
            stepTab(index: 1, title: "Permissions")
            stepTab(index: 2, title: "Placement")
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .background(Color.primary.opacity(0.02))
    }

    private func stepTab(index: Int, title: String) -> some View {
        let isActive = currentStep == index
        let isDone = currentStep > index
        return Button {
            currentStep = index
        } label: {
            VStack(spacing: 10) {
                HStack(spacing: 5) {
                    if isDone {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.green)
                    }
                    Text(title)
                        .font(.system(size: 12.5, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(isActive ? Color.primary : Color.secondary)
                }

                Rectangle()
                    .fill(isActive ? BrandTheme.accent(for: colorScheme) : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize(horizontal: true, vertical: false)
            .contentShape(Rectangle())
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

        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                BrandLockupView(height: 28)
                Text("Choose your main language and translation targets.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 24)
            .padding(.horizontal, 24)

            VStack(spacing: 0) {
                pickerRow(title: "Main language") {
                    Picker("", selection: nativeBinding) {
                        ForEach(viewModel.availableLanguages) { lang in
                            Label {
                                Text(lang.displayName)
                            } icon: {
                                Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
                            }
                            .tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 215)
                }

                Divider().opacity(0.35)

                pickerRow(title: "Primary target") {
                    Picker("", selection: primaryBinding) {
                        ForEach(viewModel.availableLanguages.filter { $0 != native }) { lang in
                            Label {
                                Text(lang.displayName)
                            } icon: {
                                Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
                            }
                            .tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 215)
                }

                Divider().opacity(0.35)

                pickerRow(title: "Second target (optional)") {
                    Picker("", selection: secondaryBinding) {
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
                    .labelsHidden()
                    .frame(width: 215)
                }
            }
            .background(Color.primary.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BrandTheme.hairline, lineWidth: 1)
            )
            .padding(.horizontal, 24)

            HStack(spacing: 12) {
                Text("Routing")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let secondary {
                    HStack(spacing: 6) {
                        Text("Any")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                        routeFlagPill(native)
                        Text("·")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 2)
                        routeFlagPill(native)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                        routeFlagPill(primary)
                        Text("+")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.tertiary)
                        routeFlagPill(secondary)
                    }
                } else {
                    HStack(spacing: 6) {
                        routeFlagPill(primary)
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                        routeFlagPill(native)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .turboCardGroup(cornerRadius: 9)
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Step 2: Permissions & Packs

    private var permissionsAndPacksStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Permissions & offline packs")
                        .font(.system(size: 18, weight: .bold))
                    Text("Grant Accessibility for ⌘C + ⌘C and verify language packs.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                // Accessibility Card
                VStack(alignment: .leading, spacing: 8) {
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

                    if !hotkeyMonitor.isAccessibilityTrusted {
                        Text("Tip: After reinstalling an update, toggle Translate Turbo off and back on in System Settings → Privacy & Security → Accessibility.")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(14)
                .background(Color.primary.opacity(0.03))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                )

                // Offline Language Packs Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Offline language packs")
                            .font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Button("Refresh") {
                            Task { await viewModel.refreshLanguageStatus() }
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 12))
                    }

                    if let downloadStatusNote {
                        Text(downloadStatusNote)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.settings.trackedLanguagePairs.enumerated()), id: \.element.id) { index, pair in
                            if index > 0 {
                                Divider().opacity(0.35)
                            }
                            let status = viewModel.packStatuses[pair]
                            HStack {
                                HStack(spacing: 6) {
                                    LanguageFlagIcon(language: pair.source, width: 16, height: 11.5)
                                    Text(pair.source.displayName)
                                    Text("→").foregroundStyle(.tertiary)
                                    LanguageFlagIcon(language: pair.target, width: 16, height: 11.5)
                                    Text(pair.target.displayName)
                                }
                                .font(.system(size: 12.5))
                                Spacer()
                                packBadge(status: status, pair: pair)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                        }
                    }
                    .background(Color.primary.opacity(0.02))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
                }
                .padding(14)
                .background(Color.primary.opacity(0.03))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 1)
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
                    Text("Window placement")
                        .font(.system(size: 18, weight: .bold))
                    Text("Position of the quick card when you press ⌘C twice or click the icon next to selected text.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(WindowPlacementMode.allCases) { mode in
                        let isSelected = viewModel.settings.windowPlacement == mode
                        Button {
                            viewModel.settings.windowPlacement = mode
                        } label: {
                            PlacementOptionCard(mode: mode, isSelected: isSelected)
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Shortcuts")
                        .font(.system(size: 13, weight: .semibold))

                    VStack(spacing: 0) {
                        shortcutTableRow(("⌘C × 2", "Quick card near text"), ("⌥Space", "Full translator"))
                        Divider().opacity(0.35)
                        shortcutTableRow(("⌘E", "Expand or collapse"), ("⌘B / ⌘⇧N", "Save & Word Notes"))
                        Divider().opacity(0.35)
                        shortcutTableRow(("⌘D", "Toggle dual targets"), ("↵ / Esc", "Copy or close"))
                    }
                    .background(Color.primary.opacity(0.025))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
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
                Button("Skip") {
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
                .buttonStyle(TurboPrimaryButtonStyle(cornerRadius: 7, horizontalPadding: 16, verticalPadding: 6))
                .font(.system(size: 12.5, weight: .semibold))
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Finish") {
                    completeOnboarding()
                }
                .buttonStyle(TurboPrimaryButtonStyle(cornerRadius: 7, horizontalPadding: 16, verticalPadding: 6))
                .font(.system(size: 12.5, weight: .semibold))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.02))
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

    private func shortcutTableRow(_ left: (String, String), _ right: (String, String)) -> some View {
        HStack(spacing: 0) {
            shortcutCell(left.0, left.1)
            Rectangle().fill(BrandTheme.hairline).frame(width: 1)
            shortcutCell(right.0, right.1)
        }
    }

    private func routeFlagPill(_ language: AppLanguage) -> some View {
        HStack(spacing: 4) {
            LanguageFlagIcon(language: language, width: 14, height: 10)
            Text(language.shortBadge)
                .font(.system(size: 11, weight: .semibold))
        }
        .padding(.horizontal, 6.5)
        .padding(.vertical, 3)
        .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 5.5, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 0.75)
        )
    }

    private func shortcutCell(_ key: String, _ label: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            KbdHint(key: key)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7.5)
        .frame(maxWidth: .infinity)
    }
}

struct PlacementOptionCard: View {
    let mode: WindowPlacementMode
    let isSelected: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            PlacementMiniPreview(mode: mode, isSelected: isSelected)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(mode.shortTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(BrandTheme.accent(for: colorScheme))
                    }
                }
                Text(shortExplanation)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .background(isSelected ? BrandTheme.accentSoft(for: colorScheme) : BrandTheme.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? BrandTheme.accentBorder(for: colorScheme) : BrandTheme.hairline, lineWidth: isSelected ? 1.25 : 1)
        )
    }

    private var shortExplanation: String {
        switch mode {
        case .nearSelection:
            return "Compact card right beside your selection."
        case .smartSide:
            return "Opposite edge from your cursor."
        case .topRight:
            return "Fixed in the top-right corner."
        case .center:
            return "Centered near the top of screen."
        }
    }
}

struct PlacementMiniPreview: View {
    let mode: WindowPlacementMode
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.primary.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                )

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 6.5)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                HStack(spacing: 2) {
                    Circle().fill(Color.primary.opacity(0.24)).frame(width: 2.5, height: 2.5)
                    Circle().fill(Color.primary.opacity(0.24)).frame(width: 2.5, height: 2.5)
                    Circle().fill(Color.primary.opacity(0.24)).frame(width: 2.5, height: 2.5)
                }
                .padding(.leading, 3.5)
            }

            // Quiet neutral document mock lines + highlighted line
            VStack(alignment: .leading, spacing: 3) {
                RoundedRectangle(cornerRadius: 1).fill(Color.primary.opacity(0.14)).frame(width: 24, height: 2.5)
                RoundedRectangle(cornerRadius: 1.5).fill(Color.primary.opacity(0.30)).frame(width: mode == .nearSelection ? 34 : 26, height: 4)
                if mode != .nearSelection {
                    RoundedRectangle(cornerRadius: 1).fill(Color.primary.opacity(0.10)).frame(width: 20, height: 2.5)
                }
            }
            .offset(x: 7, y: mode == .nearSelection ? 12 : 17)

            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(isSelected ? BrandTheme.violet : Color.primary.opacity(0.32))
                .overlay(
                    VStack(alignment: .leading, spacing: 2.5) {
                        RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.85)).frame(width: mode == .nearSelection ? 26 : 18, height: 2)
                        RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.45)).frame(width: mode == .nearSelection ? 18 : 14, height: 2)
                    }
                    .padding(3)
                )
                .frame(width: panelWidth, height: panelHeight)
                .offset(x: panelOffset.x, y: panelOffset.y)

            if mode == .smartSide {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .offset(x: 34, y: 37)
            }
        }
        .frame(width: 82, height: 52)
    }

    private var panelWidth: CGFloat {
        switch mode {
        case .nearSelection: return 38
        case .center: return 34
        case .smartSide, .topRight: return 26
        }
    }

    private var panelHeight: CGFloat {
        switch mode {
        case .nearSelection: return 17
        case .center: return 22
        case .smartSide, .topRight: return 30
        }
    }

    private var panelOffset: CGPoint {
        switch mode {
        case .nearSelection:
            return CGPoint(x: 7, y: 25)
        case .smartSide:
            return CGPoint(x: 50, y: 13)
        case .topRight:
            return CGPoint(x: 51, y: 10)
        case .center:
            return CGPoint(x: 24, y: 13)
        }
    }
}
