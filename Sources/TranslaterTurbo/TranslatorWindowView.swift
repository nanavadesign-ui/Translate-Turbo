import SwiftUI
import Translation
import TranslaterTurboCore

struct TranslatorWindowView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let speechService: SpeechService
    @Bindable var focusState: PanelFocusState

    var isStaticPreview: Bool = false
    let canPasteBack: () -> Bool
    let onCopyPrimary: () -> Void
    let onCopySecondary: () -> Void
    let onPastePrimary: () -> Void
    let onPasteSecondary: () -> Void
    let onOpenSettings: () -> Void
    var onCollapse: (() -> Void)? = nil
    let onClose: () -> Void

    @FocusState private var isSourceFocused: Bool
    @State private var downloadConfig: TranslationSession.Configuration?

    private let router = LanguageRouter()

    var body: some View {
        GeometryReader { proxy in
            let isCompactWidth = proxy.size.width < 580
            let isCompactHeader = proxy.size.width < 520

            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    headerBar(compact: isCompactHeader)
                    Divider().opacity(0.42)

                    if !isStaticPreview && !hotkeyMonitor.isAccessibilityTrusted {
                        accessibilityBanner
                        Divider().opacity(0.35)
                    }

                    if let missingPair = viewModel.missingPackPair {
                        missingPackBanner(for: missingPair)
                        Divider().opacity(0.35)
                    }

                    adaptiveBody(compactVertical: isCompactWidth)

                    Divider().opacity(0.42)
                    footerBar(compact: isCompactWidth)
                }

                if let toast = viewModel.toastMessage {
                    toastPill(toast)
                        .padding(.trailing, 18)
                        .padding(.bottom, 38)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .animation(.easeOut(duration: 0.16), value: viewModel.toastMessage)
        .frame(minWidth: 420, minHeight: 360)
        .background {
            if isStaticPreview {
                Color(red: 0.11, green: 0.12, blue: 0.15)
            } else {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.32))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(BrandTheme.borderGradient, lineWidth: 1)
        )
        .tint(BrandTheme.violet)
        .onChange(of: focusState.focusEditorNonce) { _, _ in
            isSourceFocused = true
        }
        .prepareTranslationTask(
            downloadConfig,
            onSuccess: {
                downloadConfig = nil
                viewModel.showToast("Language pack downloaded")
                await viewModel.handlePackDownloadCompleted()
            },
            onFailure: { message in
                downloadConfig = nil
                viewModel.errorMessage = message
            }
        )
    }

    // MARK: - Header

    private func headerBar(compact: Bool) -> some View {
        HStack(spacing: compact ? 6 : 9) {
            BrandMarkView(size: compact ? 15 : 18)

            sourceLanguageMenu(compact: compact)

            Button {
                viewModel.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Swap languages (⌘S)")

            targetQuickSelector(compact: compact)

            Spacer(minLength: 6)

            latencyBadge

            Button {
                viewModel.isPinned.toggle()
            } label: {
                Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(viewModel.isPinned ? BrandTheme.violetBright : Color.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(viewModel.isPinned ? "Unpin window" : "Pin window on top")

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,)")

            if let onCollapse {
                Button {
                    onCollapse()
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Collapse to mini card (⌘E)")
            }

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close (Esc / ⌘W)")
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background {
            if !isStaticPreview {
                WindowDragHandle()
            }
        }
    }

    @ViewBuilder
    private func sourceLanguageMenu(compact: Bool) -> some View {
        let labelView = HStack(spacing: 5) {
            LanguageFlagIcon(language: viewModel.sourceLanguage, width: 17, height: 12.5)
            if viewModel.isAutoDetectSource {
                Text(compact ? viewModel.sourceLanguage.shortBadge : "Auto · \(viewModel.sourceLanguage.shortBadge)")
            } else {
                Text(compact ? viewModel.sourceLanguage.shortBadge : viewModel.sourceLanguage.displayName)
            }
            Image(systemName: "chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 11.5, weight: .medium))
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

        if isStaticPreview {
            labelView
        } else {
            Menu {
                Button {
                    viewModel.selectSourceLanguage(nil)
                } label: {
                    if viewModel.isAutoDetectSource {
                        Label("Auto-Detect", systemImage: "checkmark")
                    } else {
                        Text("Auto-Detect")
                    }
                }

                Divider()

                ForEach(viewModel.settings.preferredLanguages) { lang in
                    Button {
                        viewModel.selectSourceLanguage(lang)
                    } label: {
                        languageMenuTitle(lang, selected: !viewModel.isAutoDetectSource && viewModel.sourceLanguage == lang)
                    }
                }

                let extras = viewModel.availableLanguages.filter { !viewModel.settings.preferredLanguages.contains($0) }
                if !extras.isEmpty {
                    Divider()
                    ForEach(extras) { lang in
                        Button {
                            viewModel.selectSourceLanguage(lang)
                        } label: {
                            languageMenuTitle(lang, selected: !viewModel.isAutoDetectSource && viewModel.sourceLanguage == lang)
                        }
                    }
                }
            } label: {
                labelView
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private func targetQuickSelector(compact: Bool) -> some View {
        let profile = viewModel.settings.languageProfile
        let quickTargets = Array(router.quickSingleTargets(for: viewModel.sourceLanguage, profile: profile).prefix(2))
        let dualPair = router.dualTargets(for: viewModel.sourceLanguage, profile: profile)
        let dualLabel = "\(dualPair.primary.shortBadge) + \(dualPair.secondary.shortBadge)"

        return HStack(spacing: 4) {
            ForEach(quickTargets) { lang in
                let isSelected = !viewModel.isDualMode && viewModel.primaryTarget == lang
                Button {
                    viewModel.selectSingleTarget(lang)
                } label: {
                    HStack(spacing: 5) {
                        LanguageFlagIcon(language: lang, width: 16, height: 11.5)
                        Text(lang.shortBadge)
                    }
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(isSelected ? BrandTheme.violetBright.opacity(0.22) : Color.primary.opacity(0.05))
                    .foregroundStyle(isSelected ? BrandTheme.violetBright : Color.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .fixedSize()
            }

            Button {
                viewModel.toggleDualMode()
            } label: {
                Group {
                    if compact {
                        Image(systemName: "rectangle.split.1x2")
                            .font(.system(size: 10.5, weight: .semibold))
                    } else {
                        Text(dualLabel)
                            .font(.system(size: 11, weight: viewModel.isDualMode ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4.5)
                .background(viewModel.isDualMode ? BrandTheme.violetBright.opacity(0.22) : Color.primary.opacity(0.05))
                .foregroundStyle(viewModel.isDualMode ? BrandTheme.violetBright : Color.primary)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .fixedSize()
            .help("Show two translations at once (⌘D)")

            let overflowLabel = HStack(spacing: 4) {
                if !viewModel.isDualMode && !quickTargets.contains(viewModel.primaryTarget) {
                    HStack(spacing: 4) {
                        LanguageFlagIcon(language: viewModel.primaryTarget, width: 15, height: 11)
                        Text(viewModel.primaryTarget.shortBadge)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                }
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 4.5)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            if isStaticPreview {
                overflowLabel
            } else {
                Menu {
                    ForEach(viewModel.availableLanguages.filter { $0 != viewModel.sourceLanguage }) { lang in
                        Button {
                            viewModel.selectSingleTarget(lang)
                        } label: {
                            languageMenuTitle(lang, selected: !viewModel.isDualMode && viewModel.primaryTarget == lang)
                        }
                    }
                } label: {
                    overflowLabel
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Choose any target language")
            }
        }
    }

    @ViewBuilder
    private var latencyBadge: some View {
        if viewModel.isTranslating {
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
        } else if viewModel.wasCacheHit {
            Label("cache", systemImage: "bolt.fill")
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(.green)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.12))
                .clipShape(Capsule())
        } else if let ms = viewModel.lastLatencyMs {
            Label("\(ms) ms", systemImage: "bolt")
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.05))
                .clipShape(Capsule())
        }
    }

    // MARK: - Banners

    private var accessibilityBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(.orange)
            Text("Enable Accessibility for global ⌘C + ⌘C")
                .font(.system(size: 11.5))
                .lineLimit(1)
            Spacer()
            Button("Enable") {
                hotkeyMonitor.requestAccessibilityPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.10))
    }

    private func missingPackBanner(for pair: LanguagePair) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(BrandTheme.violetBright)
            Text("Apple pack \(pair.source.shortBadge) → \(pair.target.shortBadge) needed")
                .font(.system(size: 11.5))
                .lineLimit(1)
            Spacer()
            Button("Download") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(BrandTheme.violet)
            .controlSize(.small)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .background(BrandTheme.violet.opacity(0.12))
    }

    // MARK: - Adaptive Body

    @ViewBuilder
    private func adaptiveBody(compactVertical: Bool) -> some View {
        if compactVertical {
            VStack(spacing: 10) {
                sourcePane(compact: true)
                    .frame(minHeight: 100, maxHeight: 128)
                    .background(Color.primary.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 12)

                translationArea(compact: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            HStack(spacing: 0) {
                sourcePane(compact: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider().opacity(0.42)

                translationArea(compact: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func sourcePane(compact: Bool) -> some View {
        let sourceBinding = Binding<String>(
            get: { viewModel.sourceText },
            set: { newValue in
                guard newValue != viewModel.sourceText else { return }
                viewModel.sourceText = newValue
                viewModel.sourceTextDidChange()
            }
        )

        return VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                if viewModel.sourceText.isEmpty {
                    Text(compact ? "Double-press ⌘C anywhere or type here..." : "Select text in any app and press ⌘C twice,\nor start typing here...")
                        .font(.system(size: compact ? 13.5 : 14.5))
                        .foregroundStyle(.tertiary)
                        .padding(.top, compact ? 12 : 16)
                        .padding(.horizontal, compact ? 14 : 20)
                        .allowsHitTesting(false)
                }

                if isStaticPreview {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(viewModel.sourceText)
                            .font(.system(size: compact ? 13.5 : 15))
                            .lineSpacing(3)
                            .foregroundStyle(compact ? .secondary : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, compact ? 14 : 20)
                    .padding(.vertical, compact ? 12 : 16)
                } else {
                    TextEditor(text: sourceBinding)
                        .font(.system(size: compact ? 13.5 : 15))
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, compact ? 10 : 15)
                        .padding(.vertical, compact ? 9 : 13)
                        .focused($isSourceFocused)
                }
            }

            HStack(spacing: 8) {
                if !viewModel.sourceText.isEmpty {
                    Text("\(viewModel.sourceText.count) chars")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if !viewModel.sourceText.isEmpty {
                    Button {
                        speechService.toggleSpeak(
                            viewModel.sourceText,
                            language: viewModel.sourceLanguage,
                            tag: "source"
                        )
                    } label: {
                        Image(systemName: speechService.activeTag == "source" ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 11.5))
                            .foregroundStyle(speechService.activeTag == "source" ? BrandTheme.violetBright : Color.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Speak source text")

                    Button {
                        viewModel.clearSourceText()
                        isSourceFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Clear text")
                }
            }
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.bottom, compact ? 8 : 12)
            .frame(height: compact ? 26 : 34)
        }
    }

    @ViewBuilder
    private func translationArea(compact: Bool) -> some View {
        if viewModel.isDualMode, let secondary = viewModel.secondaryTarget {
            dualTranslationPane(primary: viewModel.primaryTarget, secondary: secondary, compact: compact)
        } else {
            singleTranslationPane(compact: compact)
        }
    }

    private func singleTranslationPane(compact: Bool) -> some View {
        let content = VStack(alignment: .leading, spacing: 8) {
            if !viewModel.primaryTranslation.isEmpty {
                Text(viewModel.primaryTranslation)
                    .font(.system(size: compact ? 15 : 15.5))
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if let error = viewModel.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            } else if viewModel.isTranslating {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Translating...")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Translation will appear here instantly")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, compact ? 12 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)

        return VStack(spacing: 0) {
            if isStaticPreview {
                VStack(spacing: 0) {
                    content
                    Spacer(minLength: 0)
                }
            } else {
                ScrollView {
                    content
                }
            }

            HStack(spacing: 8) {
                if !viewModel.primaryTranslation.isEmpty {
                    Button {
                        speechService.toggleSpeak(
                            viewModel.primaryTranslation,
                            language: viewModel.primaryTarget,
                            tag: "primary"
                        )
                    } label: {
                        Image(systemName: speechService.activeTag == "primary" ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 12))
                            .foregroundStyle(speechService.activeTag == "primary" ? BrandTheme.violetBright : Color.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Speak translation")
                }

                Spacer()

                if canPasteBack() && !viewModel.primaryTranslation.isEmpty {
                    Button {
                        onPastePrimary()
                    } label: {
                        Text("Paste ⌘↵")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button {
                    onCopyPrimary()
                } label: {
                    Text("Copy ↵")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandTheme.violet)
                .controlSize(.small)
                .disabled(viewModel.primaryTranslation.isEmpty)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
            .frame(height: 38)
        }
    }

    private func dualTranslationPane(primary: AppLanguage, secondary: AppLanguage, compact: Bool) -> some View {
        VStack(spacing: 9) {
            dualCard(
                language: primary,
                text: viewModel.primaryTranslation,
                shortcutHint: "⌘1",
                speechTag: "primary",
                onCopy: onCopyPrimary,
                onPaste: onPastePrimary
            )

            dualCard(
                language: secondary,
                text: viewModel.secondaryTranslation,
                shortcutHint: "⌘2",
                speechTag: "secondary",
                onCopy: onCopySecondary,
                onPaste: onPasteSecondary
            )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, compact ? 8 : 12)
    }

    private func dualCard(
        language: AppLanguage,
        text: String,
        shortcutHint: String,
        speechTag: String,
        onCopy: @escaping () -> Void,
        onPaste: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                LanguageFlagIcon(language: language, width: 16, height: 11.5)
                Text(language.nativeName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                if !text.isEmpty {
                    Button {
                        speechService.toggleSpeak(text, language: language, tag: speechTag)
                    } label: {
                        Image(systemName: speechService.activeTag == speechTag ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 11))
                            .foregroundStyle(speechService.activeTag == speechTag ? BrandTheme.violetBright : Color.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if canPasteBack() {
                        Button {
                            onPaste()
                        } label: {
                            Image(systemName: "arrow.uturn.left.circle")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Replace selected text")
                    }

                    Button {
                        onCopy()
                    } label: {
                        Text("Copy \(shortcutHint)")
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 5)

            if isStaticPreview {
                VStack(spacing: 0) {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 14))
                        .lineSpacing(3)
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 10)
            } else {
                ScrollView {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 14))
                        .lineSpacing(3)
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Footer

    private func footerBar(compact: Bool) -> some View {
        HStack(spacing: compact ? 10 : 14) {
            shortcutLegend(key: "Tab", label: "lang")
            shortcutLegend(key: "⌘D", label: "dual")
            if !compact {
                shortcutLegend(key: "⌘S", label: "swap")
            }
            shortcutLegend(key: "↵", label: "copy")
            if canPasteBack() {
                shortcutLegend(key: "⌘↵", label: "paste")
            }
            if !compact && onCollapse != nil {
                shortcutLegend(key: "⌘E", label: "mini")
            }
            shortcutLegend(key: "Esc", label: "close")
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8.5)
        .background(Color.primary.opacity(0.025))
    }

    private func shortcutLegend(key: String, label: String) -> some View {
        HStack(spacing: 3.5) {
            Text(key)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    private func toastPill(_ message: String) -> some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.regularMaterial)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }

    @ViewBuilder
    private func languageMenuTitle(_ lang: AppLanguage, selected: Bool) -> some View {
        Label {
            Text(selected ? "\(lang.displayName) ✓" : lang.displayName)
        } icon: {
            Image(nsImage: LanguageFlagRenderer.menuImage(for: lang))
        }
    }
}

extension View {
    nonisolated func prepareTranslationTask(
        _ configuration: TranslationSession.Configuration?,
        onSuccess: @escaping @MainActor () async -> Void,
        onFailure: @escaping @MainActor (String) -> Void
    ) -> some View {
        translationTask(configuration) { session in
            do {
                try await session.prepareTranslation()
                await onSuccess()
            } catch {
                let message = error.localizedDescription
                await onFailure(message)
            }
        }
    }
}
