import SwiftUI
import Translation
import TranslaterTurboCore

/// Ultra-compact floating card triggered by ⌘C + ⌘C near the selected text, showing only the translation.
struct CompactTranslationCardView: View {
    @Bindable var viewModel: TranslatorViewModel
    let speechService: SpeechService

    var isStaticPreview: Bool = false
    var onMeasuredBodyHeight: ((CGFloat) -> Void)? = nil
    let onCopyPrimary: () -> Void
    let onCopySecondary: () -> Void
    let onExpand: () -> Void
    let onClose: () -> Void

    @State private var downloadConfig: TranslationSession.Configuration?
    @State private var copiedTag: String?
    @State private var copiedResetTask: Task<Void, Never>?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                microHeader

                if viewModel.isTranslating {
                    TranslatingHairlineBar()
                }

                if let missingPair = viewModel.missingPackPair {
                    compactMissingPackBanner(for: missingPair)
                    Divider().opacity(0.32)
                }

                translationBody
            }

            if let toast = viewModel.toastMessage {
                ToastPill(
                    message: toast,
                    systemImage: toast.hasPrefix("Removed") ? "bookmark.slash" : "checkmark.circle.fill"
                )
                .padding(.trailing, 10)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.14), value: viewModel.toastMessage)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .turboPanelSurface(isStaticPreview: isStaticPreview, cornerRadius: 13)
        .ignoresSafeArea()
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

    // MARK: - Minimalist Top Control Row

    private var microHeader: some View {
        HStack(spacing: 8) {
            BrandMarkView(size: 13.5)

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                if !viewModel.primaryTranslation.isEmpty {
                    let isSpeaking = speechService.activeTag == "compact-primary"
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 11,
                        frameSize: 22,
                        isActive: isSpeaking,
                        accessibilityLabel: isSpeaking ? "Stop speaking" : "Speak translation",
                        helpText: isSpeaking ? "Stop speaking" : "Speak translation"
                    ) {
                        speechService.toggleSpeak(
                            viewModel.primaryTranslation,
                            language: viewModel.primaryTarget,
                            tag: "compact-primary"
                        )
                    }

                    SaveToNotesButton(viewModel: viewModel, iconSize: 11, frameSize: 22)

                    let isCopied = copiedTag == "compact-primary"
                    PanelIconButton(
                        systemName: isCopied ? "checkmark" : "doc.on.doc",
                        iconSize: 10.5,
                        frameSize: 22,
                        isActive: isCopied,
                        activeColor: .green,
                        weight: isCopied ? .semibold : .medium,
                        accessibilityLabel: "Copy translation",
                        helpText: "Copy translation (↵)"
                    ) {
                        triggerCopiedFlash("compact-primary")
                        onCopyPrimary()
                    }

                    PanelVerticalDivider(height: 12)
                }

                PanelIconButton(
                    systemName: "arrow.up.left.and.arrow.down.right",
                    iconSize: 10.5,
                    frameSize: 22,
                    accessibilityLabel: "Expand full translator",
                    helpText: "Expand full translator (⌘E)"
                ) {
                    onExpand()
                }

                PanelIconButton(
                    systemName: "xmark",
                    iconSize: 10.5,
                    frameSize: 22,
                    weight: .semibold,
                    accessibilityLabel: "Close",
                    helpText: "Close (Esc / ⌘W)"
                ) {
                    onClose()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 9)
        .padding(.bottom, 4)
        .background {
            if !isStaticPreview {
                WindowDragHandle()
            }
        }
    }

    // MARK: - Missing Pack Banner

    private func compactMissingPackBanner(for pair: LanguagePair) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(BrandTheme.accent(for: colorScheme))
            Text("Download \(pair.source.shortBadge) → \(pair.target.shortBadge) pack")
                .font(.system(size: 11.5))
                .lineLimit(1)
            Spacer()
            Button("Install") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(BrandTheme.violet)
            .controlSize(.mini)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(BrandTheme.subtleFill)
    }

    // MARK: - Translation Body

    @ViewBuilder
    private var translationBody: some View {
        let paddedContent = translationContent
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)

        if isStaticPreview {
            paddedContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView(.vertical) {
                paddedContent
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { _, newHeight in
                        onMeasuredBodyHeight?(newHeight)
                    }
            }
            .scrollBounceBehavior(.basedOnSize)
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
                .font(.system(size: 15.5, weight: .regular))
                .tracking(-0.12)
                .lineSpacing(3.5)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if viewModel.isTranslating {
            HStack(spacing: 6) {
                Text("Translating…")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
        } else if let error = viewModel.errorMessage {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.red)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.red.opacity(0.24), lineWidth: 0.75)
                )
        } else {
            Text("No translation yet — press ⌘E to type")
                .font(.system(size: 13))
                .foregroundStyle(.tertiary)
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
                LanguageFlagIcon(language: language, width: 15, height: 11)
                Text(language.shortBadge)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !text.isEmpty {
                    let isSpeaking = speechService.activeTag == tag
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 10,
                        frameSize: 20,
                        isActive: isSpeaking,
                        accessibilityLabel: "Speak \(language.displayName) translation",
                        helpText: "Speak translation"
                    ) {
                        speechService.toggleSpeak(text, language: language, tag: tag)
                    }

                    let isCopied = copiedTag == tag
                    PanelIconButton(
                        systemName: isCopied ? "checkmark" : "doc.on.doc",
                        iconSize: 9.5,
                        frameSize: 20,
                        isActive: isCopied,
                        activeColor: .green,
                        weight: isCopied ? .semibold : .medium,
                        accessibilityLabel: "Copy \(language.displayName) translation",
                        helpText: "Copy translation"
                    ) {
                        triggerCopiedFlash(tag)
                        onCopy()
                    }
                }
            }

            if !text.isEmpty {
                Text(text)
                    .font(.system(size: 14))
                    .lineSpacing(3)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if viewModel.isTranslating {
                Text("Translating…")
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            }
        }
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
}
