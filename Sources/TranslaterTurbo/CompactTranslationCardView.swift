import SwiftUI
import Translation
import TranslaterTurboCore

/// Ultra-compact floating card triggered by ⌘C + ⌘C near the selected text, showing only the translation.
struct CompactTranslationCardView: View {
    @Bindable var viewModel: TranslatorViewModel
    let speechService: SpeechService

    var isStaticPreview: Bool = false
    let onCopyPrimary: () -> Void
    let onCopySecondary: () -> Void
    let onExpand: () -> Void
    let onClose: () -> Void

    @State private var downloadConfig: TranslationSession.Configuration?

    private let router = LanguageRouter()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                microHeader
                Divider().opacity(0.36)

                if let missingPair = viewModel.missingPackPair {
                    compactMissingPackBanner(for: missingPair)
                    Divider().opacity(0.32)
                }

                translationBody
            }

            if let toast = viewModel.toastMessage {
                Label(toast, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.regularMaterial)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
                    .padding(.trailing, 10)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.14), value: viewModel.toastMessage)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            if isStaticPreview {
                Color(red: 0.11, green: 0.12, blue: 0.15)
            } else {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color(nsColor: .windowBackgroundColor).opacity(0.34))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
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

    // MARK: - Micro Header

    private var microHeader: some View {
        let profile = viewModel.settings.languageProfile
        let quickTargets = Array(router.quickSingleTargets(for: viewModel.sourceLanguage, profile: profile).prefix(2))

        return HStack(spacing: 4) {
            sourceFlagMenu

            Image(systemName: "arrow.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)

            ForEach(quickTargets) { lang in
                let isSelected = !viewModel.isDualMode && viewModel.primaryTarget == lang
                Button {
                    viewModel.selectSingleTarget(lang)
                } label: {
                    Text("\(lang.flag) \(lang.shortBadge)")
                        .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
                .fixedSize()
            }

            Button {
                viewModel.toggleDualMode()
            } label: {
                Image(systemName: "rectangle.split.1x2")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 20, height: 20)
                    .background(viewModel.isDualMode ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.05))
                    .foregroundStyle(viewModel.isDualMode ? Color.accentColor : Color.secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Dual translations (⌘D)")

            overflowTargetMenu(quickTargets: quickTargets)

            Spacer(minLength: 4)

            if viewModel.isTranslating {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.62)
                    .frame(width: 16, height: 16)
            }

            if !viewModel.primaryTranslation.isEmpty {
                Button {
                    speechService.toggleSpeak(
                        viewModel.primaryTranslation,
                        language: viewModel.primaryTarget,
                        tag: "compact-primary"
                    )
                } label: {
                    Image(systemName: speechService.activeTag == "compact-primary" ? "stop.circle.fill" : "speaker.wave.2")
                        .font(.system(size: 10.5))
                        .foregroundStyle(speechService.activeTag == "compact-primary" ? Color.accentColor : Color.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Speak translation")

                Button {
                    onCopyPrimary()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Copy translation (↵)")
            }

            Button {
                onExpand()
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Open full translator (⌘E)")

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 7)
        .background {
            if !isStaticPreview {
                WindowDragHandle()
            }
        }
    }

    @ViewBuilder
    private var sourceFlagMenu: some View {
        let badge = Text(viewModel.sourceLanguage.flag)
            .font(.system(size: 12.5))
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

        if isStaticPreview {
            badge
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
                        menuTitle(lang, selected: !viewModel.isAutoDetectSource && viewModel.sourceLanguage == lang)
                    }
                }
            } label: {
                badge
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Source: \(viewModel.sourceLanguage.displayName)")
        }
    }

    @ViewBuilder
    private func overflowTargetMenu(quickTargets: [AppLanguage]) -> some View {
        let showExtraBadge = !viewModel.isDualMode && !quickTargets.contains(viewModel.primaryTarget)
        let labelView = HStack(spacing: 3) {
            if showExtraBadge {
                Text(viewModel.primaryTarget.shortBadge)
                    .font(.system(size: 10, weight: .semibold))
            }
            Image(systemName: "globe")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(height: 20)
        .padding(.horizontal, showExtraBadge ? 5 : 4)
        .background(Color.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

        if isStaticPreview {
            labelView
        } else {
            Menu {
                ForEach(viewModel.availableLanguages.filter { $0 != viewModel.sourceLanguage }) { lang in
                    Button {
                        viewModel.selectSingleTarget(lang)
                    } label: {
                        menuTitle(lang, selected: !viewModel.isDualMode && viewModel.primaryTarget == lang)
                    }
                }
            } label: {
                labelView
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Choose target language (Tab)")
        }
    }

    @ViewBuilder
    private func menuTitle(_ lang: AppLanguage, selected: Bool) -> some View {
        if selected {
            Label("\(lang.flag) \(lang.displayName)", systemImage: "checkmark")
        } else {
            Text("\(lang.flag) \(lang.displayName)")
        }
    }

    // MARK: - Missing Pack Banner

    private func compactMissingPackBanner(for pair: LanguagePair) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(.blue)
            Text("Download \(pair.source.shortBadge) → \(pair.target.shortBadge) pack")
                .font(.system(size: 11))
                .lineLimit(1)
            Spacer()
            Button("Install") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Color.blue.opacity(0.10))
    }

    // MARK: - Translation Body

    @ViewBuilder
    private var translationBody: some View {
        if isStaticPreview {
            translationContent
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView(.vertical) {
                translationContent
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var translationContent: some View {
        if viewModel.isDualMode, let secondary = viewModel.secondaryTarget {
            VStack(alignment: .leading, spacing: 8) {
                compactDualRow(
                    language: viewModel.primaryTarget,
                    text: viewModel.primaryTranslation,
                    tag: "compact-primary",
                    onCopy: onCopyPrimary
                )

                Divider().opacity(0.32)

                compactDualRow(
                    language: secondary,
                    text: viewModel.secondaryTranslation,
                    tag: "compact-secondary",
                    onCopy: onCopySecondary
                )
            }
        } else if !viewModel.primaryTranslation.isEmpty {
            Text(viewModel.primaryTranslation)
                .font(.system(size: 14.5))
                .lineSpacing(3)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if viewModel.isTranslating {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.75)
                Text("Translating…")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
        } else if let error = viewModel.errorMessage {
            Text(error)
                .font(.system(size: 12))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func compactDualRow(
        language: AppLanguage,
        text: String,
        tag: String,
        onCopy: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("\(language.flag) \(language.shortBadge)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !text.isEmpty {
                    Button {
                        speechService.toggleSpeak(text, language: language, tag: tag)
                    } label: {
                        Image(systemName: speechService.activeTag == tag ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 10))
                            .foregroundStyle(speechService.activeTag == tag ? Color.accentColor : Color.secondary)
                    }
                    .buttonStyle(.plain)

                    Button {
                        onCopy()
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !text.isEmpty {
                Text(text)
                    .font(.system(size: 13.5))
                    .lineSpacing(2.5)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if viewModel.isTranslating {
                Text("Translating…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
