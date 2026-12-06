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
        AppLanguage.coreLanguages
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
        let history = TranslationHistoryStore(defaults: defaults, storageKey: "preview-history")
        let hotkeyMonitor = GlobalHotkeyMonitor(settings: settings)
        let speechService = SpeechService()

        // 1. Dual Mode (Russian -> German + English)
        let dualVM = TranslatorViewModel(
            engine: PreviewTranslationProvider(),
            settings: settings,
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

        let dualView = framedBackdrop(width: 840, height: 470) {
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
                onClose: {}
            )
            .frame(width: 740, height: 380)
            .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: dualView, to: dirURL.appendingPathComponent("dual-mode.png"))

        // 2. Single Mode (German -> Russian)
        let singleVM = TranslatorViewModel(
            engine: PreviewTranslationProvider(),
            settings: settings,
            history: history
        )
        singleVM.isAutoDetectSource = true
        singleVM.sourceLanguage = .german
        singleVM.primaryTarget = .russian
        singleVM.secondaryTarget = nil
        singleVM.isDualMode = false
        singleVM.sourceText = "Guten Morgen! Translate Turbo übersetzt ausgewählte Texte in jeder macOS-App sofort per Doppelklick auf ⌘C — komplett offline, ohne Cloud-Verzögerung und ohne Electron."
        singleVM.primaryTranslation = "Доброе утро! Translate Turbo мгновенно переводит выделенный текст в любом приложении macOS по двойному нажатию ⌘C — полностью офлайн, без облачных задержек и без Electron."
        singleVM.lastLatencyMs = 31
        singleVM.wasCacheHit = false

        let singleView = framedBackdrop(width: 840, height: 470) {
            TranslatorWindowView(
                viewModel: singleVM,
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
                onClose: {}
            )
            .frame(width: 740, height: 380)
            .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: singleView, to: dirURL.appendingPathComponent("single-mode.png"))

        // 3. Settings & Offline Language Packs
        let settingsPreview = framedBackdrop(width: 700, height: 520) {
            StaticSettingsPreviewCard()
                .frame(width: 570, height: 432)
                .shadow(color: .black.opacity(0.55), radius: 28, y: 14)
        }
        try writePNG(view: settingsPreview, to: dirURL.appendingPathComponent("settings.png"))
    }

    private static func framedBackdrop<Content: View>(
        width: CGFloat,
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.07, blue: 0.16),
                    Color(red: 0.07, green: 0.13, blue: 0.28),
                    Color(red: 0.05, green: 0.09, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color(red: 0.11, green: 0.38, blue: 0.96).opacity(0.24))
                .frame(width: 420, height: 420)
                .blur(radius: 90)
                .offset(x: -180, y: -120)

            Circle()
                .fill(Color(red: 0.04, green: 0.68, blue: 0.96).opacity(0.18))
                .frame(width: 360, height: 360)
                .blur(radius: 85)
                .offset(x: 200, y: 130)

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

private struct StaticSettingsPreviewCard: View {
    private let pairs: [(String, String)] = [
        ("🇩🇪 DE → 🇷🇺 RU", "Installed"),
        ("🇷🇺 RU → 🇩🇪 DE", "Installed"),
        ("🇬🇧 EN → 🇷🇺 RU", "Installed"),
        ("🇷🇺 RU → 🇬🇧 EN", "Installed"),
        ("🇩🇪 DE → 🇬🇧 EN", "Installed"),
        ("🇬🇧 EN → 🇩🇪 DE", "Installed")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Window Title Bar + Tabs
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
                    Text("SMART ROUTING")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        settingRow("Default target for Russian", value: "🇩🇪 German (DE)")
                        Divider().opacity(0.3)
                        settingRow("Auto-show DE + EN for short Russian phrases", value: "Enabled (≤ 120 chars)")
                        Divider().opacity(0.3)
                        settingRow("Apple Translation strategy", value: "Turbo (Low Latency)")
                    }
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("APPLE OFFLINE LANGUAGE PACKS (DE / EN / RU)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(pairs, id: \.0) { pair in
                            HStack {
                                Text(pair.0)
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                Spacer()
                                Label(pair.1, systemImage: "checkmark.circle.fill")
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
        .background(active ? Color.accentColor.opacity(0.22) : Color.clear)
        .foregroundStyle(active ? Color.accentColor : Color.secondary)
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
