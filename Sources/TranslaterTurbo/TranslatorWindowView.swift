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
    let onClose: () -> Void

    @FocusState private var isSourceFocused: Bool
    @State private var downloadConfig: TranslationSession.Configuration?

    private let router = LanguageRouter()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                headerBar
                Divider().opacity(0.45)

                if !isStaticPreview && !hotkeyMonitor.isAccessibilityTrusted {
                    accessibilityBanner
                    Divider().opacity(0.35)
                }

                if let missingPair = viewModel.missingPackPair {
                    missingPackBanner(for: missingPair)
                    Divider().opacity(0.35)
                }

                splitBody
                Divider().opacity(0.45)
                footerBar
            }

            if let toast = viewModel.toastMessage {
                toastPill(toast)
                    .padding(.trailing, 16)
                    .padding(.bottom, 38)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.16), value: viewModel.toastMessage)
        .frame(minWidth: 640, minHeight: 340)
        .background {
            if isStaticPreview {
                Color(red: 0.11, green: 0.12, blue: 0.15)
            } else {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.35))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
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

    private var headerBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.tint)
                Text("Turbo")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 4)

            sourceLanguageMenu

            Button {
                viewModel.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Swap languages (⌘S)")

            targetQuickSelector

            Spacer(minLength: 8)

            latencyBadge

            Button {
                viewModel.isPinned.toggle()
            } label: {
                Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(viewModel.isPinned ? Color.accentColor : Color.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(viewModel.isPinned ? "Unpin window" : "Pin window on top")

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,)")

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var sourceLanguageMenu: some View {
        let labelView = HStack(spacing: 5) {
            Text(viewModel.sourceLanguage.flag)
            if viewModel.isAutoDetectSource {
                Text("Auto · \(viewModel.sourceLanguage.shortBadge)")
            } else {
                Text(viewModel.sourceLanguage.displayName)
            }
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 12, weight: .medium))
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

                ForEach(AppLanguage.coreLanguages) { lang in
                    Button {
                        viewModel.selectSourceLanguage(lang)
                    } label: {
                        languageMenuTitle(lang, selected: !viewModel.isAutoDetectSource && viewModel.sourceLanguage == lang)
                    }
                }

                let extras = viewModel.availableLanguages.filter { !AppLanguage.coreLanguages.contains($0) }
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
            .fixedSize()
        }
    }

    private var targetQuickSelector: some View {
        let quickTargets = router.quickSingleTargets(for: viewModel.sourceLanguage)
        let dualPair = router.dualTargets(for: viewModel.sourceLanguage)
        let dualLabel = "\(dualPair.primary.shortBadge) + \(dualPair.secondary.shortBadge)"

        return HStack(spacing: 4) {
            ForEach(quickTargets) { lang in
                let isSelected = !viewModel.isDualMode && viewModel.primaryTarget == lang
                Button {
                    viewModel.selectSingleTarget(lang)
                } label: {
                    Text("\(lang.flag) \(lang.shortBadge)")
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                viewModel.toggleDualMode()
            } label: {
                Text(dualLabel)
                    .font(.system(size: 11.5, weight: viewModel.isDualMode ? .semibold : .medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(viewModel.isDualMode ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.05))
                    .foregroundStyle(viewModel.isDualMode ? Color.accentColor : Color.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Show two translations at once (⌘D)")

            let overflowLabel = HStack(spacing: 3) {
                if !viewModel.isDualMode && !quickTargets.contains(viewModel.primaryTarget) {
                    Text("\(viewModel.primaryTarget.flag) \(viewModel.primaryTarget.shortBadge)")
                        .font(.system(size: 11, weight: .semibold))
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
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
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.green)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.12))
                .clipShape(Capsule())
        } else if let ms = viewModel.lastLatencyMs {
            Label("\(ms) ms", systemImage: "bolt")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.05))
                .clipShape(Capsule())
        }
    }

    // MARK: - Banners

    private var accessibilityBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .foregroundStyle(.orange)
            Text("Grant Accessibility access to enable global ⌘C + ⌘C")
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer()
            Button("Enable") {
                hotkeyMonitor.requestAccessibilityPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.10))
    }

    private func missingPackBanner(for pair: LanguagePair) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(.blue)
            Text("Offline Apple pack \(pair.source.displayName) → \(pair.target.displayName) is not installed")
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer()
            Button("Download Now") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.blue.opacity(0.10))
    }

    // MARK: - Split Body

    private var splitBody: some View {
        let sourceBinding = Binding<String>(
            get: { viewModel.sourceText },
            set: { newValue in
                guard newValue != viewModel.sourceText else { return }
                viewModel.sourceText = newValue
                viewModel.sourceTextDidChange()
            }
        )

        return HStack(spacing: 0) {
            // Left Pane: Source
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    if viewModel.sourceText.isEmpty {
                        Text("Select text in any app and press ⌘C twice,\nor start typing here...")
                            .font(.system(size: 14.5))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 14)
                            .padding(.horizontal, 16)
                            .allowsHitTesting(false)
                    }

                    if isStaticPreview {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(viewModel.sourceText)
                                .font(.system(size: 15))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    } else {
                        TextEditor(text: sourceBinding)
                            .font(.system(size: 15))
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 10)
                            .focused($isSourceFocused)
                    }
                }

                HStack(spacing: 8) {
                    if !viewModel.sourceText.isEmpty {
                        Text("\(viewModel.sourceText.count) chars")
                            .font(.system(size: 11))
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
                                .font(.system(size: 12))
                                .foregroundStyle(speechService.activeTag == "source" ? Color.accentColor : Color.secondary)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Speak source text")

                        Button {
                            viewModel.clearSourceText()
                            isSourceFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Clear text")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
                .frame(height: 32)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.45)

            // Right Pane: Translation
            Group {
                if viewModel.isDualMode, let secondary = viewModel.secondaryTarget {
                    dualTranslationPane(primary: viewModel.primaryTarget, secondary: secondary)
                } else {
                    singleTranslationPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var singleTranslationPane: some View {
        let content = VStack(alignment: .leading, spacing: 8) {
            if !viewModel.primaryTranslation.isEmpty {
                Text(viewModel.primaryTranslation)
                    .font(.system(size: 15.5))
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
                    .font(.system(size: 14.5))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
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
                            .foregroundStyle(speechService.activeTag == "primary" ? Color.accentColor : Color.secondary)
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
                .controlSize(.small)
                .disabled(viewModel.primaryTranslation.isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .frame(height: 36)
        }
    }

    private func dualTranslationPane(primary: AppLanguage, secondary: AppLanguage) -> some View {
        VStack(spacing: 8) {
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
        .padding(10)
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
                Text("\(language.flag) \(language.nativeName)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                if !text.isEmpty {
                    Button {
                        speechService.toggleSpeak(text, language: language, tag: speechTag)
                    } label: {
                        Image(systemName: speechService.activeTag == speechTag ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 11))
                            .foregroundStyle(speechService.activeTag == speechTag ? Color.accentColor : Color.secondary)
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
            .padding(.horizontal, 10)
            .padding(.top, 7)
            .padding(.bottom, 4)

            if isStaticPreview {
                VStack(spacing: 0) {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 14.5))
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 8)
            } else {
                ScrollView {
                    Text(text.isEmpty ? (viewModel.isTranslating ? "Translating..." : "—") : text)
                        .font(.system(size: 14.5))
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: 14) {
            shortcutLegend(key: "Tab", label: "language")
            shortcutLegend(key: "⌘D", label: "2 langs")
            shortcutLegend(key: "⌘S", label: "swap")
            shortcutLegend(key: "↵", label: "copy")
            if canPasteBack() {
                shortcutLegend(key: "⌘↵", label: "paste")
            }
            shortcutLegend(key: "Esc", label: "close")
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.025))
    }

    private func shortcutLegend(key: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10.5))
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
        if selected {
            Label("\(lang.flag) \(lang.displayName)", systemImage: "checkmark")
        } else {
            Text("\(lang.flag) \(lang.displayName)")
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
