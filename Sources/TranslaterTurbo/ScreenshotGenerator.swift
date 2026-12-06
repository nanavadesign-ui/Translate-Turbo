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
                .frame(width: 600, height: 530)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: onboardingView, to: dirURL.appendingPathComponent("onboarding.png"))

        // 4. Onboarding Step 3 Preview (Visual Placement Diagrams + Shortcuts)
        let placementView = framedBackdrop(width: 740, height: 610) {
            StaticPlacementPreviewCard()
                .frame(width: 600, height: 530)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: placementView, to: dirURL.appendingPathComponent("placement.png"))

        // 5. Settings & Offline Language Packs
        let settingsView = framedBackdrop(width: 720, height: 604) {
            StaticSettingsPreviewCard()
                .frame(width: 580, height: 528)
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
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.03, blue: 0.16),
                    Color(red: 0.11, green: 0.07, blue: 0.31),
                    Color(red: 0.07, green: 0.04, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.42, green: 0.23, blue: 1.00).opacity(0.28))
                .frame(width: 440, height: 440)
                .blur(radius: 95)
                .offset(x: -195, y: -125)

            Circle()
                .fill(Color(red: 1.00, green: 0.24, blue: 0.55).opacity(0.20))
                .frame(width: 360, height: 360)
                .blur(radius: 90)
                .offset(x: 210, y: 125)

            Circle()
                .fill(Color(red: 1.00, green: 0.79, blue: 0.24).opacity(0.11))
                .frame(width: 240, height: 240)
                .blur(radius: 80)
                .offset(x: 40, y: 160)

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
                        .background(BrandTheme.violet.opacity(0.36))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    HStack(spacing: 4) {
                        Image(systemName: "command")
                            .font(.system(size: 9.5, weight: .bold))
                        Text("C × 2 pressed here")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundStyle(BrandTheme.violetBright)
                    .padding(.top, 2)
                }

                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.10)).frame(height: 10)
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.08)).frame(width: 260, height: 10)
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.06)).frame(width: 210, height: 10)
            }
            .padding(18)

            Spacer(minLength: 0)

            Divider().opacity(0.35)
            HStack {
                BrandLockupView(height: 18)
                Spacer()
                Text("v1.5.0 • Offline macOS")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
    }
}

private struct StaticOnboardingPreviewCard: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                stepChip("1. Languages", active: true, done: false)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                stepChip("2. Permissions & Packs", active: false, done: false)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                stepChip("3. Placement & Shortcuts", active: false, done: false)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.03))

            Divider().opacity(0.35)

            VStack(spacing: 14) {
                VStack(spacing: 8) {
                    AppIconBadgeView(size: 68)
                    BrandLockupView(height: 24)
                    Text("Pick your main language and the languages you translate into.\nYou can customize or switch anytime.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 14)

                VStack(spacing: 0) {
                    dropdownRow(title: "Your Main Language", language: .english)
                    Divider().opacity(0.3)
                    dropdownRow(title: "Primary Target Language", language: .german)
                    Divider().opacity(0.3)
                    dropdownRow(title: "Second Target (Optional)", language: .spanish)
                }
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
                .padding(.horizontal, 28)

                HStack(spacing: 12) {
                    Image(systemName: "arrow.triangle.branch")
                        .foregroundStyle(BrandTheme.violetBright)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Smart Automatic Routing")
                            .font(.system(size: 12, weight: .semibold))
                        HStack(spacing: 5) {
                            Text("Foreign →")
                            LanguageFlagIcon(language: .english, width: 14, height: 10)
                            Text("EN")
                            Text("•").foregroundStyle(.tertiary)
                            LanguageFlagIcon(language: .english, width: 14, height: 10)
                            Text("EN →")
                            LanguageFlagIcon(language: .german, width: 14, height: 10)
                            Text("DE +")
                            LanguageFlagIcon(language: .spanish, width: 14, height: 10)
                            Text("ES")
                        }
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(BrandTheme.softSurfaceGradient)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(BrandTheme.violetBright.opacity(0.24), lineWidth: 1)
                )
                .padding(.horizontal, 28)
            }

            Spacer(minLength: 0)

            Divider().opacity(0.35)

            HStack {
                Text("Skip Setup")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Continue")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BrandTheme.violet)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.03))
        }
        .background(Color(red: 0.11, green: 0.12, blue: 0.15))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func stepChip(_ title: String, active: Bool, done: Bool) -> some View {
        HStack(spacing: 4) {
            if done {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.green)
            }
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(active ? BrandTheme.violetBright.opacity(0.22) : Color.clear)
        .foregroundStyle(active ? BrandTheme.violetBright : Color.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func dropdownRow(title: String, language: AppLanguage) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            HStack(spacing: 6) {
                LanguageFlagIcon(language: language, width: 16, height: 11.5)
                Text(language.displayName)
                    .font(.system(size: 12.5))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .frame(width: 170, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct StaticPlacementPreviewCard: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                stepChip("1. Languages", active: false, done: true)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                stepChip("2. Permissions & Packs", active: false, done: true)
                Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(.tertiary)
                stepChip("3. Placement & Shortcuts", active: true, done: false)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.03))

            Divider().opacity(0.35)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Where Should the Translator Appear?")
                        .font(.system(size: 18, weight: .bold))
                    Text("Choose how Translate Turbo opens on your screen when you press ⌘C twice.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    PlacementOptionCard(mode: .nearSelection, isSelected: true)
                    PlacementOptionCard(mode: .smartSide, isSelected: false)
                    PlacementOptionCard(mode: .topRight, isSelected: false)
                    PlacementOptionCard(mode: .center, isSelected: false)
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
            .padding(22)

            Spacer(minLength: 0)

            Divider().opacity(0.35)

            HStack {
                Text("Back")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                Spacer()
                Text("Start Using Translate Turbo")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BrandTheme.violet)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.03))
        }
        .background(Color(red: 0.11, green: 0.12, blue: 0.15))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func stepChip(_ title: String, active: Bool, done: Bool) -> some View {
        HStack(spacing: 4) {
            if done {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.green)
            }
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(active ? BrandTheme.violetBright.opacity(0.22) : Color.clear)
        .foregroundStyle(active ? BrandTheme.violetBright : Color.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func shortcutCard(_ key: String, _ label: String) -> some View {
        HStack(spacing: 8) {
            Text(key)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

private struct StaticSettingsPreviewCard: View {
    private let pairs: [(source: AppLanguage, target: AppLanguage, status: String)] = [
        (.german, .english, "Installed"),
        (.english, .german, "Installed"),
        (.spanish, .english, "Installed"),
        (.english, .spanish, "Installed"),
        (.german, .spanish, "Installed"),
        (.spanish, .german, "Installed")
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 7) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 11, height: 11)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 11, height: 11)
                    Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.25)).frame(width: 11, height: 11)
                    Spacer()
                    Text("Settings — Translate Turbo")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Color.clear.frame(width: 45, height: 11)
                }

                HStack(spacing: 12) {
                    tabPill("General", icon: "slider.horizontal.3", active: false)
                    tabPill("Languages & Packs", icon: "globe", active: true)
                    tabPill("History", icon: "clock.arrow.circlepath", active: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR LANGUAGES & PLACEMENT")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        HStack {
                            Text("Your main language")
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
                            Text("Primary & second targets")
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
                        settingRow("⌘C + ⌘C popup style", value: "Compact Card (Translation Only)")
                        Divider().opacity(0.3)
                        settingRow("Window position", value: "Near Text (Recommended)")
                        Divider().opacity(0.3)
                        settingRow("Dock icon & menu bar", value: "Visible in Dock + Menu Bar")
                    }
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("APPLE OFFLINE LANGUAGE PACKS")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(pairs.indices, id: \.self) { idx in
                            let pair = pairs[idx]
                            HStack {
                                HStack(spacing: 5) {
                                    LanguageFlagIcon(language: pair.source, width: 15, height: 11)
                                    Text(pair.source.shortBadge)
                                    Text("→").foregroundStyle(.tertiary)
                                    LanguageFlagIcon(language: pair.target, width: 15, height: 11)
                                    Text(pair.target.shortBadge)
                                }
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                Spacer()
                                Label(pair.status, systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.green)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                    }
                }
            }
            .padding(18)

            Spacer(minLength: 0)

            Divider().opacity(0.35)
            HStack {
                BrandLockupView(height: 18)
                Spacer()
                Text("v1.5.0 • Offline macOS")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .background(Color(red: 0.11, green: 0.12, blue: 0.15))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func tabPill(_ title: String, icon: String, active: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11))
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(active ? BrandTheme.violetBright.opacity(0.24) : Color.clear)
        .foregroundStyle(active ? BrandTheme.violetBright : Color.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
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
