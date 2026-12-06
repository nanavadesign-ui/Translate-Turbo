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

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                microHeader

                if let missingPair = viewModel.missingPackPair {
                    compactMissingPackBanner(for: missingPair)
                    Divider().opacity(0.32)
                }

                translationBody
            }

            if let toast = viewModel.toastMessage {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(BrandTheme.violetBright)
                    Text(toast)
                }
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
                .strokeBorder(BrandTheme.borderGradient, lineWidth: 1)
        )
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
        HStack(spacing: 6) {
            BrandMarkView(size: 13)

            if viewModel.isTranslating {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.55)
                    .frame(width: 16, height: 16)
            }

            Spacer(minLength: 8)

            HStack(spacing: 4) {
                if !viewModel.primaryTranslation.isEmpty {
                    Button {
                        speechService.toggleSpeak(
                            viewModel.primaryTranslation,
                            language: viewModel.primaryTarget,
                            tag: "compact-primary"
                        )
                    } label: {
                        Image(systemName: speechService.activeTag == "compact-primary" ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 9.5))
                            .foregroundStyle(
                                speechService.activeTag == "compact-primary"
                                    ? BrandTheme.violetBright
                                    : Color.secondary.opacity(0.85)
                            )
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Speak translation")

                    Button {
                        onCopyPrimary()
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.secondary.opacity(0.85))
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Copy translation (↵)")
                }

                Button {
                    onExpand()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.secondary.opacity(0.85))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Expand full translator (⌘E)")

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.secondary.opacity(0.85))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Close (Esc / ⌘W)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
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
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(Color.blue.opacity(0.10))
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
                .font(.system(size: 15))
                .lineSpacing(3.5)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if viewModel.isTranslating {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.75)
                Text("Translating…")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
        } else if let error = viewModel.errorMessage {
            Text(error)
                .font(.system(size: 12.5))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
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
                    Button {
                        speechService.toggleSpeak(text, language: language, tag: tag)
                    } label: {
                        Image(systemName: speechService.activeTag == tag ? "stop.circle.fill" : "speaker.wave.2")
                            .font(.system(size: 9.5))
                            .foregroundStyle(speechService.activeTag == tag ? BrandTheme.violetBright : Color.secondary.opacity(0.85))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onCopy()
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.secondary.opacity(0.85))
                    }
                    .buttonStyle(.plain)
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
}
