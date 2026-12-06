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
        .frame(width: 610, height: 555)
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
        .padding(.horizontal, 22)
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
            VStack(spacing: 10) {
                AppIconBadgeView(size: 68)
                Text("Welcome to Translate Turbo")
                    .font(.system(size: 21, weight: .bold))
                Text("Pick your main language and the languages you translate into.\nYou can customize or switch anytime.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 20)

            VStack(spacing: 0) {
                pickerRow(title: "Your Main Language") {
                    Picker("", selection: nativeBinding) {
                        ForEach(viewModel.availableLanguages) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 215)
                }

                Divider().opacity(0.35)

                pickerRow(title: "Primary Target Language") {
                    Picker("", selection: primaryBinding) {
                        ForEach(viewModel.availableLanguages.filter { $0 != native }) { lang in
                            Text("\(lang.flag) \(lang.displayName)").tag(lang.code)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 215)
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
                    .frame(width: 215)
                }
            }
            .background(Color.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, 28)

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
            .padding(.horizontal, 28)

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
                    Text("Where Should the Translator Appear?")
                        .font(.system(size: 18, weight: .bold))
                    Text("Choose how Translate Turbo opens on your screen when you press ⌘C twice.")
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
                    Text("Quick Keyboard Shortcuts")
                        .font(.system(size: 13, weight: .semibold))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        shortcutCard("⌘C + ⌘C", "Quick card near selection")
                        shortcutCard("⌥Space", "Open full translator")
                        shortcutCard("⌘E", "Expand / collapse card")
                        shortcutCard("Tab", "Cycle target language")
                        shortcutCard("⌘D", "Toggle dual-language view")
                        shortcutCard("↵ (Enter)", "Copy & close card")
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
        .padding(.horizontal, 22)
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

struct AppIconBadgeView: View {
    var size: CGFloat = 68

    var body: some View {
        Image(nsImage: resolvedAppIcon())
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }

    private func resolvedAppIcon() -> NSImage {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icnsImage = NSImage(contentsOf: icnsURL) {
            if let bestRep = icnsImage.representations.max(by: { $0.pixelsWide < $1.pixelsWide }) {
                let singleRep = NSImage(size: NSSize(width: bestRep.pixelsWide, height: bestRep.pixelsHigh))
                singleRep.addRepresentation(bestRep)
                return singleRep
            }
            return icnsImage
        }
        let localIconURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("docs/assets/app-icon.png")
        if let fileImage = NSImage(contentsOf: localIconURL) {
            return fileImage
        }
        return NSApp?.applicationIconImage ?? NSImage(size: NSSize(width: size, height: size))
    }
}

struct BrandLockupView: View {
    var height: CGFloat = 22
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(nsImage: resolvedLockupImage())
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(height: height)
    }

    private func resolvedLockupImage() -> NSImage {
        let isDark = colorScheme == .dark
        let resourceName = isDark ? "BrandLockupDark" : "BrandLockupLight"
        if let url = Bundle.main.url(forResource: resourceName, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }

        let filename = isDark
            ? "turbo-06-horizontal-oneline_color-dark-bg_512px.png"
            : "turbo-06-horizontal-oneline_color-light-bg_512px.png"
        let localURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("translator-turbo-brand/translator-turbo-brand/png")
            .appendingPathComponent(filename)
        if let fileImage = NSImage(contentsOf: localURL) {
            return fileImage
        }

        return AppIconBadgeView(size: height).resolvedFallbackIcon(size: height)
    }
}

private extension AppIconBadgeView {
    func resolvedFallbackIcon(size: CGFloat) -> NSImage {
        NSApp?.applicationIconImage ?? NSImage(size: NSSize(width: size, height: size))
    }
}

struct PlacementOptionCard: View {
    let mode: WindowPlacementMode
    let isSelected: Bool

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
                            .foregroundStyle(Color.accentColor)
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
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .background(isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var shortExplanation: String {
        switch mode {
        case .nearSelection:
            return "Tiny card right beside your selected text."
        case .smartSide:
            return "Docks on the opposite edge from your cursor."
        case .topRight:
            return "Always docks in the top-right corner."
        case .center:
            return "Centered near the top (Spotlight style)."
        }
    }
}

struct PlacementMiniPreview: View {
    let mode: WindowPlacementMode
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Mini macOS desktop frame
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.primary.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                )

            // Mini menu bar strip
            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 6)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

            // Faint mock document lines + orange selection pill
            VStack(alignment: .leading, spacing: 3) {
                RoundedRectangle(cornerRadius: 1).fill(Color.primary.opacity(0.16)).frame(width: 24, height: 2.5)
                RoundedRectangle(cornerRadius: 1.5).fill(Color.orange.opacity(0.70)).frame(width: mode == .nearSelection ? 34 : 26, height: 4)
                if mode != .nearSelection {
                    RoundedRectangle(cornerRadius: 1).fill(Color.primary.opacity(0.12)).frame(width: 20, height: 2.5)
                }
            }
            .offset(x: 7, y: mode == .nearSelection ? 12 : 17)

            // Mini Translate Turbo floating panel
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.accentColor.opacity(0.75))
                .overlay(
                    VStack(alignment: .leading, spacing: 2.5) {
                        RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.80)).frame(width: mode == .nearSelection ? 26 : 18, height: 2)
                        RoundedRectangle(cornerRadius: 1).fill(Color.white.opacity(0.45)).frame(width: mode == .nearSelection ? 18 : 14, height: 2)
                    }
                    .padding(3)
                )
                .frame(width: panelWidth, height: panelHeight)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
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
