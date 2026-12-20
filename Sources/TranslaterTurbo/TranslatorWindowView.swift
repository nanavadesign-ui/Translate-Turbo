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
    var onOpenNotes: () -> Void = {}
    var onCollapse: (() -> Void)? = nil
    let onClose: () -> Void

    @FocusState private var isSourceFocused: Bool
    @State private var downloadConfig: TranslationSession.Configuration?
    @State private var copiedTag: String?
    @State private var copiedResetTask: Task<Void, Never>?
    @State private var swapRotation: Double = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let router = LanguageRouter()

    var body: some View {
        GeometryReader { proxy in
            let isCompactWidth = proxy.size.width < 580
            let isCompactHeader = proxy.size.width < 520

            ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 0) {
                    headerBar(compact: isCompactHeader)
                    ZStack(alignment: .center) {
                        Divider().opacity(0.42)
                        if viewModel.isTranslating {
                            TranslatingHairlineBar()
                        }
                    }
                    .frame(height: 1.5)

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
                    ToastPill(
                        message: toast,
                        systemImage: toast.hasPrefix("Removed") ? "bookmark.slash" : "checkmark.circle.fill"
                    )
                    .padding(.trailing, 18)
                    .padding(.bottom, 42)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .animation(.easeOut(duration: 0.16), value: viewModel.toastMessage)
        .frame(minWidth: 420, minHeight: 360)
        .turboPanelSurface(isStaticPreview: isStaticPreview, cornerRadius: 14)
        .tint(BrandTheme.accent(for: colorScheme))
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
        HStack(spacing: compact ? 6 : 8) {
            BrandMarkView(size: compact ? 15 : 17)

            sourceLanguageMenu(compact: compact)

            Button {
                if !reduceMotion {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
                        swapRotation += 180
                    }
                }
                viewModel.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(swapRotation))
                    .frame(width: 24, height: 24)
                    .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 0.75)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(TactileScaleButtonStyle(reduceMotion: reduceMotion))
            .help("Swap languages (⌘S)")
            .accessibilityLabel("Swap languages")

            targetQuickSelector(compact: compact)

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                SaveToNotesButton(viewModel: viewModel, iconSize: 11.5, frameSize: 24)

                PanelIconButton(
                    systemName: "text.book.closed",
                    iconSize: 11.5,
                    frameSize: 24,
                    badgeCount: viewModel.notes.notes.count > 0 ? viewModel.notes.notes.count : nil,
                    accessibilityLabel: "Open Word Notes",
                    helpText: "Word Notes (⌘⇧N)"
                ) {
                    onOpenNotes()
                }

                PanelVerticalDivider(height: 14)

                PanelIconButton(
                    systemName: viewModel.isPinned ? "pin.fill" : "pin",
                    iconSize: 11,
                    frameSize: 24,
                    isActive: viewModel.isPinned,
                    accessibilityLabel: viewModel.isPinned ? "Unpin window" : "Pin window on top",
                    helpText: viewModel.isPinned ? "Unpin window" : "Pin window on top"
                ) {
                    viewModel.isPinned.toggle()
                }

                PanelIconButton(
                    systemName: "gearshape",
                    iconSize: 11.5,
                    frameSize: 24,
                    accessibilityLabel: "Settings",
                    helpText: "Settings (⌘,)"
                ) {
                    onOpenSettings()
                }

                if let onCollapse {
                    PanelIconButton(
                        systemName: "arrow.down.right.and.arrow.up.left",
                        iconSize: 10.5,
                        frameSize: 24,
                        weight: .semibold,
                        accessibilityLabel: "Collapse to mini card",
                        helpText: "Collapse to mini card (⌘E)"
                    ) {
                        onCollapse()
                    }
                }

                PanelIconButton(
                    systemName: "xmark",
                    iconSize: 10.5,
                    frameSize: 24,
                    weight: .semibold,
                    accessibilityLabel: "Close",
                    helpText: "Close (Esc / ⌘W)"
                ) {
                    onClose()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background {
            if !isStaticPreview {
                WindowDragHandle()
            }
        }
    }

    @ViewBuilder
    private func sourceLanguageMenu(compact: Bool) -> some View {
        let labelView = HStack(spacing: 6) {
            LanguageFlagIcon(language: viewModel.sourceLanguage, width: 16, height: 11.5)
            if viewModel.isAutoDetectSource {
                Text(compact ? viewModel.sourceLanguage.shortBadge : "Auto · \(viewModel.sourceLanguage.shortBadge)")
            } else {
                Text(compact ? viewModel.sourceLanguage.shortBadge : viewModel.sourceLanguage.displayName)
            }
            Image(systemName: "chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 12, weight: .medium))
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(BrandTheme.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 1)
        )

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

        return HStack(spacing: 6) {
            // Unified pill segmented control for quick target & dual selection
            HStack(spacing: 2) {
                ForEach(quickTargets, id: \.id) { lang in
                    let isSelected = !viewModel.isDualMode && viewModel.primaryTarget == lang
                    Button {
                        viewModel.selectSingleTarget(lang)
                    } label: {
                        HStack(spacing: 5) {
                            LanguageFlagIcon(language: lang, width: 15, height: 11)
                            Text(lang.shortBadge)
                        }
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? BrandTheme.accentSoft(for: colorScheme) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(isSelected ? BrandTheme.accentBorder(for: colorScheme) : Color.clear, lineWidth: 0.75)
                        )
                        .foregroundStyle(isSelected ? BrandTheme.accentText(for: colorScheme) : Color.primary.opacity(0.86))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileScaleButtonStyle(reduceMotion: reduceMotion))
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
                                .font(.system(size: 11.5, weight: viewModel.isDualMode ? .semibold : .medium))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(viewModel.isDualMode ? BrandTheme.accentSoft(for: colorScheme) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(viewModel.isDualMode ? BrandTheme.accentBorder(for: colorScheme) : Color.clear, lineWidth: 0.75)
                    )
                    .foregroundStyle(viewModel.isDualMode ? BrandTheme.accentText(for: colorScheme) : Color.primary.opacity(0.86))
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileScaleButtonStyle(reduceMotion: reduceMotion))
                .fixedSize()
                .help("Show two translations at once (⌘D)")
            }
            .padding(2.5)
            .background(colorScheme == .dark ? Color.black.opacity(0.22) : Color.black.opacity(0.045))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(BrandTheme.hairline, lineWidth: 0.85)
            )

            let overflowLabel = HStack(spacing: 4) {
                if !viewModel.isDualMode && !quickTargets.contains(viewModel.primaryTarget) {
                    HStack(spacing: 4) {
                        LanguageFlagIcon(language: viewModel.primaryTarget, width: 15, height: 11)
                        Text(viewModel.primaryTarget.shortBadge)
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                }
                Image(systemName: "globe")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .contentShape(Rectangle())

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

    // MARK: - Banners

    private var accessibilityBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            Text("Enable Accessibility for global ⌘C + ⌘C")
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer()
            Button("Enable") {
                hotkeyMonitor.requestAccessibilityPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.09))
    }

    private func missingPackBanner(for pair: LanguagePair) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(BrandTheme.accent(for: colorScheme))
            Text("Download \(pair.source.shortBadge) → \(pair.target.shortBadge) pack")
                .font(.system(size: 12))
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
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(BrandTheme.subtleFill)
    }

    // MARK: - Adaptive Body

    @ViewBuilder
    private func adaptiveBody(compactVertical: Bool) -> some View {
        if compactVertical {
            VStack(spacing: 0) {
                sourcePane(compact: true)
                    .frame(minHeight: 100, maxHeight: 128)

                Divider().opacity(0.42)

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
                        .font(.system(size: compact ? 14 : 15))
                        .foregroundStyle(.tertiary)
                        .padding(.top, compact ? 12 : 16)
                        .padding(.horizontal, 16)
                        .allowsHitTesting(false)
                }

                if isStaticPreview {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(viewModel.sourceText)
                            .font(.system(size: compact ? 14 : 15))
                            .lineSpacing(3.5)
                            .foregroundStyle(compact ? .secondary : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, compact ? 12 : 16)
                } else {
                    TextEditor(text: sourceBinding)
                        .font(.system(size: compact ? 14 : 15))
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 12)
                        .padding(.vertical, compact ? 9 : 13)
                        .focused($isSourceFocused)
                }
            }

            HStack(spacing: 4) {
                if viewModel.sourceText.isEmpty && !isStaticPreview {
                    Button {
                        if let pasted = NSPasteboard.general.string(forType: .string),
                           !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            viewModel.sourceText = pasted
                            viewModel.sourceTextDidChange()
                            isSourceFocused = true
                        }
                    } label: {
                        Label("Paste", systemImage: "doc.on.clipboard")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .strokeBorder(BrandTheme.hairline, lineWidth: 0.75)
                            )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .help("Paste text from clipboard")
                }

                Spacer()

                if !viewModel.sourceText.isEmpty {
                    let isSpeaking = speechService.activeTag == "source"
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 11.5,
                        frameSize: 24,
                        isActive: isSpeaking,
                        accessibilityLabel: isSpeaking ? "Stop speaking source text" : "Speak source text",
                        helpText: isSpeaking ? "Stop speaking" : "Speak source text"
                    ) {
                        speechService.toggleSpeak(
                            viewModel.sourceText,
                            language: viewModel.sourceLanguage,
                            tag: "source"
                        )
                    }

                    PanelIconButton(
                        systemName: "xmark.circle.fill",
                        iconSize: 11.5,
                        frameSize: 24,
                        accessibilityLabel: "Clear source text",
                        helpText: "Clear text"
                    ) {
                        viewModel.clearSourceText()
                        isSourceFocused = true
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, compact ? 8 : 10)
            .frame(height: compact ? 28 : 36)
        }
        .background(colorScheme == .dark ? Color.black.opacity(0.16) : Color.black.opacity(0.022))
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
                Text("Translation appears here")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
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

            HStack(spacing: 6) {
                if !viewModel.primaryTranslation.isEmpty {
                    let isSpeaking = speechService.activeTag == "primary"
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 11.5,
                        frameSize: 24,
                        isActive: isSpeaking,
                        accessibilityLabel: isSpeaking ? "Stop speaking translation" : "Speak translation",
                        helpText: isSpeaking ? "Stop speaking" : "Speak translation"
                    ) {
                        speechService.toggleSpeak(
                            viewModel.primaryTranslation,
                            language: viewModel.primaryTarget,
                            tag: "primary"
                        )
                    }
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

                let isCopied = copiedTag == "primary"
                Button {
                    triggerCopiedFlash("primary")
                    onCopyPrimary()
                } label: {
                    HStack(spacing: 4) {
                        if isCopied {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                        }
                        Text(isCopied ? "Copied" : "Copy ↵")
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(
                    TurboPrimaryButtonStyle(
                        tint: isCopied ? .green : BrandTheme.violet,
                        cornerRadius: 6.5,
                        horizontalPadding: 11,
                        verticalPadding: 4.5,
                        isDisabled: viewModel.primaryTranslation.isEmpty
                    )
                )
                .disabled(viewModel.primaryTranslation.isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .frame(height: 36)
        }
    }

    private func dualTranslationPane(primary: AppLanguage, secondary: AppLanguage, compact: Bool) -> some View {
        VStack(spacing: 0) {
            dualCard(
                language: primary,
                text: viewModel.primaryTranslation,
                shortcutHint: "⌘1",
                speechTag: "primary",
                compact: compact,
                onCopy: onCopyPrimary,
                onPaste: onPastePrimary
            )

            Divider().opacity(0.42)

            dualCard(
                language: secondary,
                text: viewModel.secondaryTranslation,
                shortcutHint: "⌘2",
                speechTag: "secondary",
                compact: compact,
                onCopy: onCopySecondary,
                onPaste: onPasteSecondary
            )
        }
    }

    private func dualCard(
        language: AppLanguage,
        text: String,
        shortcutHint: String,
        speechTag: String,
        compact: Bool,
        onCopy: @escaping () -> Void,
        onPaste: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                LanguageFlagIcon(language: language, width: 16, height: 11.5)
                Text(language.nativeName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.82))
                Text(language.shortBadge)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4.5)
                    .padding(.vertical, 1)
                    .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                Spacer()

                if !text.isEmpty {
                    let isSpeaking = speechService.activeTag == speechTag
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 11,
                        frameSize: 22,
                        isActive: isSpeaking,
                        accessibilityLabel: "Speak \(language.displayName) translation",
                        helpText: "Speak translation"
                    ) {
                        speechService.toggleSpeak(text, language: language, tag: speechTag)
                    }

                    if canPasteBack() {
                        PanelIconButton(
                            systemName: "arrow.uturn.left.circle",
                            iconSize: 11,
                            frameSize: 22,
                            accessibilityLabel: "Replace selected text with \(language.displayName)",
                            helpText: "Replace selected text"
                        ) {
                            onPaste()
                        }
                    }

                    let isCopied = copiedTag == speechTag
                    Button {
                        triggerCopiedFlash(speechTag)
                        onCopy()
                    } label: {
                        HStack(spacing: 3.5) {
                            if isCopied {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.green)
                            }
                            Text(isCopied ? "Copied" : "Copy \(shortcutHint)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(isCopied ? Color.green : Color.secondary)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .strokeBorder(isCopied ? Color.green.opacity(0.45) : BrandTheme.hairline, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, compact ? 10 : 12)
            .padding(.bottom, 6)

            if isStaticPreview {
                VStack(spacing: 0) {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 15.5))
                        .tracking(-0.12)
                        .lineSpacing(4)
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 12)
            } else {
                ScrollView {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 15.5))
                        .tracking(-0.12)
                        .lineSpacing(4)
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer Status Bar

    private func footerBar(compact: Bool) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(viewModel.isTranslating ? BrandTheme.accent(for: colorScheme) : Color.green.opacity(0.85))
                    .frame(width: 6, height: 6)
                Text(statusSummaryText)
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                if !compact {
                    KbdHint(key: "⌘B", label: "Save")
                    KbdHint(key: "⌘S", label: "Swap")
                }
                KbdHint(key: "↵", label: "Copy")
                if canPasteBack() && !compact {
                    KbdHint(key: "⌘↵", label: "Paste")
                }
                KbdHint(key: "Esc", label: "Close")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.02))
    }

    private var statusSummaryText: String {
        var parts = ["\(viewModel.sourceText.count) chars", "Offline"]
        if viewModel.isTranslating {
            parts.append("Translating…")
        } else if viewModel.wasCacheHit {
            parts.append("cached")
        } else if let ms = viewModel.lastLatencyMs {
            parts.append("\(ms) ms")
        }
        return parts.joined(separator: " · ")
    }

    private func triggerCopiedFlash(_ tag: String) {
        copiedResetTask?.cancel()
        copiedTag = tag
        copiedResetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }
            copiedTag = nil
        }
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
