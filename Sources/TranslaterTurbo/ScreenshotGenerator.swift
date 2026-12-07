import AppKit
import SwiftUI
import TranslaterTurboCore

private actor PreviewTranslationProvider: TranslationProviding {
    func translate(
        text: String,
        from source: AppLanguage,
        to target: AppLanguage,
        speedMode: TranslationSpeedMode
    ) async throws -> String {
        text
    }

    func availability(from source: AppLanguage, to target: AppLanguage) async -> LanguagePackStatus {
        .installed
    }

    func supportedLanguages() async -> [AppLanguage] {
        AppLanguage.popularLanguages
    }

    func invalidateSessions() async {}
}

@MainActor
enum ScreenshotGenerator {
    static func renderAll(to outputDirectory: String) throws {
        _ = NSApplication.shared

        let dirURL = URL(fileURLWithPath: outputDirectory, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let suiteName = "TranslateTurbo.Preview.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        settings.nativeLanguage = .english
        settings.primaryTargetLanguage = .german
        settings.secondaryTargetLanguage = .spanish
        settings.windowPlacement = .nearSelection

        let history = TranslationHistoryStore(defaults: defaults, storageKey: "preview-history")
        let hotkeyMonitor = GlobalHotkeyMonitor(settings: settings)
        let speechService = SpeechService()

        // 1. Ultra-Compact Quick Card right beside highlighted text
        let compactVM = TranslatorViewModel(
            engine: PreviewTranslationProvider(),
            settings: settings,
            history: history
        )
        compactVM.isAutoDetectSource = true
        compactVM.sourceLanguage = .german
        compactVM.primaryTarget = .english
        compactVM.secondaryTarget = .spanish
        compactVM.isDualMode = false
        compactVM.sourceText = "Die neue kompakte Karte erscheint direkt neben deinem Text — klein, sauber und sofort lesbar."
        compactVM.primaryTranslation = "The new compact card pops up right next to your selection — showing only the translation."
        compactVM.lastLatencyMs = 14
        compactVM.wasCacheHit = false

        let quickView = framedBackdrop(width: 780, height: 470) {
            ZStack(alignment: .topLeading) {
                MockEditorDocumentCard()
                    .frame(width: 600, height: 380)

                CompactTranslationCardView(
                    viewModel: compactVM,
                    speechService: speechService,
                    isStaticPreview: true,
                    onCopyPrimary: {},
                    onCopySecondary: {},
                    onExpand: {},
                    onClose: {}
                )
                .frame(width: 396, height: 102)
                .shadow(color: .black.opacity(0.60), radius: 24, y: 12)
                .offset(x: 24, y: 204)
            }
            .frame(width: 600, height: 380, alignment: .topLeading)
            .shadow(color: .black.opacity(0.42), radius: 24, y: 12)
        }
        try writePNG(view: quickView, to: dirURL.appendingPathComponent("quick-card.png"))

        // 2. Wide Dual-Language Mode (Russian -> German + English)
        let dualSettings = AppSettings(defaults: UserDefaults(suiteName: suiteName + ".dual")!)
        dualSettings.nativeLanguage = .russian
        dualSettings.primaryTargetLanguage = .german
        dualSettings.secondaryTargetLanguage = .english
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName + ".dual") }

        let dualVM = TranslatorViewModel(
            engine: PreviewTranslationProvider(),
            settings: dualSettings,
            history: history
        )
        dualVM.isAutoDetectSource = true
        dualVM.sourceLanguage = .russian
        dualVM.primaryTarget = .german
        dualVM.secondaryTarget = .english
        dualVM.isDualMode = true
        dualVM.sourceText = "Привет! Как проходит твой день?\nМожем созвониться вечером и обсудить проект."
        dualVM.primaryTranslation = "Hallo! Wie läuft dein Tag?\nWir können heute Abend telefonieren und das Projekt besprechen."
        dualVM.secondaryTranslation = "Hi! How is your day going?\nWe can jump on a call this evening and discuss the project."
        dualVM.lastLatencyMs = 24
        dualVM.wasCacheHit = false

        let dualView = framedBackdrop(width: 840, height: 480) {
            TranslatorWindowView(
                viewModel: dualVM,
                hotkeyMonitor: hotkeyMonitor,
                speechService: speechService,
                focusState: PanelFocusState(),
                isStaticPreview: true,
                canPasteBack: { true },
                onCopyPrimary: {},
                onCopySecondary: {},
                onPastePrimary: {},
                onPasteSecondary: {},
                onOpenSettings: {},
                onCollapse: {},
                onClose: {}
            )
            .frame(width: 740, height: 390)
            .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: dualView, to: dirURL.appendingPathComponent("dual-mode.png"))

        // 3. First-Run Onboarding Preview (Step 1: Languages)
        let onboardingView = framedBackdrop(width: 740, height: 610) {
            StaticOnboardingPreviewCard()
                .frame(width: 600, height: 404)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: onboardingView, to: dirURL.appendingPathComponent("onboarding.png"))

        // 4. Onboarding Step 3 Preview (Visual Placement Diagrams + Shortcuts)
        let placementView = framedBackdrop(width: 740, height: 610) {
            StaticPlacementPreviewCard()
                .frame(width: 600, height: 500)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: placementView, to: dirURL.appendingPathComponent("placement.png"))

        // 5. Settings & Offline Language Packs
        let settingsView = framedBackdrop(width: 720, height: 604) {
            StaticSettingsPreviewCard()
                .frame(width: 580, height: 472)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: settingsView, to: dirURL.appendingPathComponent("settings.png"))
    }

    private static func framedBackdrop<Content: View>(
        width: CGFloat,
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            Color(red: 0.070, green: 0.073, blue: 0.088)

            content()
        }
        .frame(width: width, height: height)
        .environment(\.colorScheme, .dark)
    }

    private static func writePNG<V: View>(view: V, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let cgImage = renderer.cgImage else {
            throw CocoaError(.fileWriteUnknown)
        }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: url)
        print("Rendered screenshot: \(url.path)")
    }
}

private struct MockEditorDocumentCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(Color.white.opacity(0.22)).frame(width: 9, height: 9)
                Circle().fill(Color.white.opacity(0.22)).frame(width: 9, height: 9)
                Circle().fill(Color.white.opacity(0.22)).frame(width: 9, height: 9)
                Spacer()
                Text("Notes — Article Draft")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
                Color.clear.frame(width: 36, height: 9)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider().opacity(0.25)

            VStack(alignment: .leading, spacing: 14) {
                Text("Produktdesign & Geschwindigkeit")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))

                Text("Eine gute Übersetzungs-App sollte im Hintergrund fast unsichtbar bleiben und erst dann helfen, wenn man sie braucht.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.45))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Die neue kompakte Karte erscheint direkt neben deinem Text — klein, sauber und sofort lesbar.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(8)
                        .background(Color(red: 0.18, green: 0.27, blue: 0.48).opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        )

                    HStack(spacing: 4) {
                        Image(systemName: "command")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("C × 2")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                }

                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.08)).frame(height: 9)
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.06)).frame(width: 260, height: 9)
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.05)).frame(width: 210, height: 9)
            }
            .padding(18)

            Spacer(minLength: 0)

            Divider().opacity(0.35)
            HStack {
                BrandLockupView(height: 18)
                Spacer()
                Text("v1.7.0 · Offline")
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .background(BrandTheme.surfaceDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 1)
        )
    }
}

private struct StaticOnboardingPreviewCard: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 24) {
                stepTab("Languages", active: true, done: false)
                stepTab("Permissions", active: false, done: false)
                stepTab("Placement", active: false, done: false)
                Spacer()
            }
            .padding(.horizontal, BrandTheme.Space.xl)
            .padding(.top, 12)

            Divider().opacity(0.35)

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    BrandLockupView(height: 28)
                    Text("Choose your main language and translation targets.")
                        .font(.system(size: BrandTheme.TypeScale.body))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 16)

                VStack(spacing: 0) {
                    dropdownRow(title: "Main language", language: .english)
                    Divider().opacity(0.3)
                    dropdownRow(title: "Primary target", language: .german)
                    Divider().opacity(0.3)
                    dropdownRow(title: "Second target", language: .spanish)
                }
                .background(BrandTheme.subtleFill)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                )

                HStack(spacing: 12) {
                    Text("Routing")
                        .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 56, alignment: .leading)

                    HStack(spacing: 6) {
                        Text("Any →")
                        LanguageFlagIcon(language: .english, width: 14, height: 10)
                        Text("EN")
                        Text("·").foregroundStyle(.tertiary)
                        LanguageFlagIcon(language: .english, width: 14, height: 10)
                        Text("EN →")
                        LanguageFlagIcon(language: .german, width: 14, height: 10)
                        Text("DE +")
                        LanguageFlagIcon(language: .spanish, width: 14, height: 10)
                        Text("ES")
                    }
                    .font(.system(size: BrandTheme.TypeScale.control))
                    .foregroundStyle(.primary)

                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(BrandTheme.subtleFill)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                )
            }
            .padding(.horizontal, BrandTheme.Space.xl)

            Spacer(minLength: 0)

            Divider().opacity(0.35)

            HStack {
                Text("Skip")
                    .font(.system(size: BrandTheme.TypeScale.control, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Continue")
                    .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BrandTheme.violet)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(.horizontal, BrandTheme.Space.xl)
            .padding(.vertical, 12)
        }
        .background(BrandTheme.surfaceDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 1)
        )
    }

    private func stepTab(_ title: String, active: Bool, done: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.green)
                }
                Text(title)
                    .font(.system(size: BrandTheme.TypeScale.control, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? .primary : .secondary)
            }
            Rectangle()
                .fill(active ? BrandTheme.violet : Color.clear)
                .frame(height: 2)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func dropdownRow(title: String, language: AppLanguage) -> some View {
        HStack {
            Text(title)
                .font(.system(size: BrandTheme.TypeScale.body, weight: .medium))
            Spacer()
            HStack(spacing: 6) {
                LanguageFlagIcon(language: language, width: 16, height: 11.5)
                Text(language.displayName)
                    .font(.system(size: BrandTheme.TypeScale.control))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(BrandTheme.hairline, lineWidth: 1)
            )
            .frame(width: 150, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct StaticPlacementPreviewCard: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 24) {
                stepTab("Languages", active: false, done: true)
                stepTab("Permissions", active: false, done: true)
                stepTab("Placement", active: true, done: false)
                Spacer()
            }
            .padding(.horizontal, BrandTheme.Space.xl)
            .padding(.top, 12)

            Divider().opacity(0.35)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Window placement")
                        .font(.system(size: BrandTheme.TypeScale.title, weight: .bold))
                    Text("Position of the quick card when you press ⌘C twice.")
                        .font(.system(size: BrandTheme.TypeScale.body))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    PlacementOptionCard(mode: .nearSelection, isSelected: true)
                    PlacementOptionCard(mode: .smartSide, isSelected: false)
                    PlacementOptionCard(mode: .topRight, isSelected: false)
                    PlacementOptionCard(mode: .center, isSelected: false)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Shortcuts")
                        .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 0) {
                        VStack(spacing: 0) {
                            shortcutRow("⌘C × 2", "Quick card")
                            Divider().opacity(0.3)
                            shortcutRow("⌥Space", "Full window")
                            Divider().opacity(0.3)
                            shortcutRow("⌘E", "Expand / collapse")
                        }
                        Rectangle()
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 1)
                        VStack(spacing: 0) {
                            shortcutRow("Tab", "Next language")
                            Divider().opacity(0.3)
                            shortcutRow("⌘D", "Dual-language view")
                            Divider().opacity(0.3)
                            shortcutRow("↵", "Copy & close")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .background(BrandTheme.subtleFill)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
                }
            }
            .padding(BrandTheme.Space.xl)

            Spacer(minLength: 0)

            Divider().opacity(0.35)

            HStack {
                Text("Back")
                    .font(.system(size: BrandTheme.TypeScale.control, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
                Spacer()
                Text("Finish")
                    .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BrandTheme.violet)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(.horizontal, BrandTheme.Space.xl)
            .padding(.vertical, 12)
        }
        .background(BrandTheme.surfaceDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 1)
        )
    }

    private func stepTab(_ title: String, active: Bool, done: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.green)
                }
                Text(title)
                    .font(.system(size: BrandTheme.TypeScale.control, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? .primary : .secondary)
            }
            Rectangle()
                .fill(active ? BrandTheme.violet : Color.clear)
                .frame(height: 2)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func shortcutRow(_ key: String, _ label: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: BrandTheme.TypeScale.meta))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(key)
                .font(.system(size: BrandTheme.TypeScale.meta, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}

private struct StaticSettingsPreviewCard: View {
    private let leftColumn: [(source: AppLanguage, target: AppLanguage)] = [
        (.german, .english),
        (.spanish, .english),
        (.german, .spanish)
    ]

    private let rightColumn: [(source: AppLanguage, target: AppLanguage)] = [
        (.english, .german),
        (.english, .spanish),
        (.spanish, .german)
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack(spacing: 7) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 11, height: 11)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 11, height: 11)
                    Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.25)).frame(width: 11, height: 11)
                    Spacer()
                    Text("Settings")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Color.clear.frame(width: 45, height: 11)
                }

                HStack(spacing: 24) {
                    settingsTab("General", active: false)
                    settingsTab("Languages", active: true)
                    settingsTab("History", active: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            Divider().opacity(0.35)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Languages")
                        .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        HStack {
                            Text("Main language")
                                .font(.system(size: 12.5))
                            Spacer()
                            HStack(spacing: 5) {
                                LanguageFlagIcon(language: .english, width: 15, height: 11)
                                Text("English (EN)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        Divider().opacity(0.3)
                        HStack {
                            Text("Targets")
                                .font(.system(size: 12.5))
                            Spacer()
                            HStack(spacing: 5) {
                                LanguageFlagIcon(language: .german, width: 15, height: 11)
                                Text("German +")
                                LanguageFlagIcon(language: .spanish, width: 15, height: 11)
                                Text("Spanish")
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        Divider().opacity(0.3)
                        settingRow("Quick card style", value: "Translation only")
                        Divider().opacity(0.3)
                        settingRow("Window placement", value: "Near selection")
                        Divider().opacity(0.3)
                        settingRow("Menu bar & Dock", value: "Dock + Menu Bar")
                    }
                    .background(BrandTheme.subtleFill)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Offline language packs")
                        .font(.system(size: BrandTheme.TypeScale.control, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(leftColumn.indices, id: \.self) { idx in
                                packRow(leftColumn[idx].source, leftColumn[idx].target)
                                if idx < leftColumn.count - 1 {
                                    Divider().opacity(0.3)
                                }
                            }
                        }
                        Rectangle()
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 1)
                        VStack(spacing: 0) {
                            ForEach(rightColumn.indices, id: \.self) { idx in
                                packRow(rightColumn[idx].source, rightColumn[idx].target)
                                if idx < rightColumn.count - 1 {
                                    Divider().opacity(0.3)
                                }
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .background(BrandTheme.subtleFill)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(BrandTheme.hairline, lineWidth: 1)
                    )
                }
            }
            .padding(16)

            Spacer(minLength: 0)

            Divider().opacity(0.35)
            HStack {
                BrandLockupView(height: 18)
                Spacer()
                Text("v1.7.0 · Offline")
                    .font(.system(size: BrandTheme.TypeScale.meta, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(BrandTheme.surfaceDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 1)
        )
    }

    private func settingsTab(_ title: String, active: Bool) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: BrandTheme.TypeScale.control, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? .primary : .secondary)
            Rectangle()
                .fill(active ? BrandTheme.violet : Color.clear)
                .frame(height: 2)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func packRow(_ source: AppLanguage, _ target: AppLanguage) -> some View {
        HStack {
            HStack(spacing: 5) {
                LanguageFlagIcon(language: source, width: 15, height: 11)
                Text(source.shortBadge)
                Text("→").foregroundStyle(.tertiary)
                LanguageFlagIcon(language: target, width: 15, height: 11)
                Text(target.shortBadge)
            }
            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.green)
                Text("Ready")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func settingRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5))
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
