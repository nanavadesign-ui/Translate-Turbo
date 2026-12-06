import SwiftUI
import Translation
import TranslaterTurboCore

struct TranslatorWindowView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let speechService: SpeechService
    @Bindable var focusState: PanelFocusState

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

                if !hotkeyMonitor.isAccessibilityTrusted {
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
        .background(.ultraThinMaterial)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.35))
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
                viewModel.showToast("Языковой пакет загружен")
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
                    .frame(width: 26, height: 24)
            }
            .buttonStyle(.borderless)
            .help("Поменять языки местами (⌘S)")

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
            }
            .buttonStyle(.borderless)
            .help(viewModel.isPinned ? "Открепить окно" : "Закрепить окно поверх других")

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help("Настройки (⌘,)")

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help("Закрыть (Esc)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var sourceLanguageMenu: some View {
        Menu {
            Button {
                viewModel.selectSourceLanguage(nil)
            } label: {
                if viewModel.isAutoDetectSource {
                    Label("Автоопределение", systemImage: "checkmark")
                } else {
                    Text("Автоопределение")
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
            HStack(spacing: 5) {
                Text(viewModel.sourceLanguage.flag)
                if viewModel.isAutoDetectSource {
                    Text("Авто · \(viewModel.sourceLanguage.shortBadge)")
                } else {
                    Text(viewModel.sourceLanguage.russianName)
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
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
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
            .help("Показать два перевода одновременно (⌘D)")

            Menu {
                ForEach(viewModel.availableLanguages.filter { $0 != viewModel.sourceLanguage }) { lang in
                    Button {
                        viewModel.selectSingleTarget(lang)
                    } label: {
                        languageMenuTitle(lang, selected: !viewModel.isDualMode && viewModel.primaryTarget == lang)
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    if !viewModel.isDualMode && !quickTargets.contains(viewModel.primaryTarget) {
                        Text("\(viewModel.primaryTarget.flag) \(viewModel.primaryTarget.shortBadge)")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Выбрать любой язык перевода")
        }
    }

    @ViewBuilder
    private var latencyBadge: some View {
        if viewModel.isTranslating {
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
        } else if viewModel.wasCacheHit {
            Label("кэш", systemImage: "bolt.fill")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.green)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.12))
                .clipShape(Capsule())
        } else if let ms = viewModel.lastLatencyMs {
            Label("\(ms) мс", systemImage: "bolt")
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
            Text("Для перехвата двойного ⌘C + ⌘C разрешите «Универсальный доступ»")
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer()
            Button("Включить") {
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
            Text("Офлайн-пакет Apple \(pair.source.russianName) → \(pair.target.russianName) ещё не установлен")
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer()
            Button("Скачать сейчас") {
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
                        Text("Выделите текст в любом приложении и дважды нажмите ⌘C,\nили начните печатать здесь...")
                            .font(.system(size: 14.5))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 14)
                            .padding(.horizontal, 16)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: sourceBinding)
                        .font(.system(size: 15))
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .focused($isSourceFocused)
                }

                HStack(spacing: 8) {
                    if !viewModel.sourceText.isEmpty {
                        Text("\(viewModel.sourceText.count) симв.")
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
                        }
                        .buttonStyle(.borderless)
                        .help("Озвучить исходный текст")

                        Button {
                            viewModel.clearSourceText()
                            isSourceFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Очистить текст")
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
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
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
                            Text("Перевожу...")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Здесь мгновенно появится перевод")
                            .font(.system(size: 14.5))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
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
                    }
                    .buttonStyle(.borderless)
                    .help("Озвучить перевод")
                }

                Spacer()

                if canPasteBack() && !viewModel.primaryTranslation.isEmpty {
                    Button {
                        onPastePrimary()
                    } label: {
                        Text("Вставить ⌘↵")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button {
                    onCopyPrimary()
                } label: {
                    Text("Копировать ↵")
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
                    }
                    .buttonStyle(.borderless)

                    if canPasteBack() {
                        Button {
                            onPaste()
                        } label: {
                            Image(systemName: "arrow.uturn.left.circle")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Заменить выделенный текст")
                    }

                    Button {
                        onCopy()
                    } label: {
                        Text("Копировать \(shortcutHint)")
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

            ScrollView {
                Text(text.isEmpty ? (viewModel.isTranslating ? "Перевожу..." : "—") : text)
                    .font(.system(size: 14.5))
                    .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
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
            shortcutLegend(key: "Tab", label: "язык")
            shortcutLegend(key: "⌘D", label: "2 языка")
            shortcutLegend(key: "⌘S", label: "обмен")
            shortcutLegend(key: "↵", label: "копировать")
            if canPasteBack() {
                shortcutLegend(key: "⌘↵", label: "вставить")
            }
            shortcutLegend(key: "Esc", label: "закрыть")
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
            Label("\(lang.flag) \(lang.russianName)", systemImage: "checkmark")
        } else {
            Text("\(lang.flag) \(lang.russianName)")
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
