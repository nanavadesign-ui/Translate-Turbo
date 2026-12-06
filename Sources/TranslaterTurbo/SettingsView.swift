import ServiceManagement
import SwiftUI
import Translation
import TranslaterTurboCore

struct SettingsView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let onOpenHistoryItem: (TranslationHistoryItem) -> Void

    @State private var downloadConfig: TranslationSession.Configuration?
    @State private var statusBanner: String?

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("Основные", systemImage: "slider.horizontal.3")
                }

            languagesTab
                .tabItem {
                    Label("Языки и пакеты", systemImage: "globe")
                }

            historyTab
                .tabItem {
                    Label("История", systemImage: "clock.arrow.circlepath")
                }
        }
        .padding(16)
        .frame(width: 550, height: 430)
        .task {
            await viewModel.refreshLanguageStatus()
        }
        .prepareTranslationTask(
            downloadConfig,
            onSuccess: {
                downloadConfig = nil
                statusBanner = "Языковой пакет успешно скачан и готов к офлайн-работе."
                await viewModel.handlePackDownloadCompleted()
            },
            onFailure: { message in
                downloadConfig = nil
                statusBanner = message
            }
        )
    }

    private var generalTab: some View {
        Form {
            Section("Быстрый вызов") {
                Toggle(
                    "Переводить по двойному нажатию ⌘C + ⌘C",
                    isOn: Binding(
                        get: { viewModel.settings.enableDoubleCopy },
                        set: { viewModel.settings.enableDoubleCopy = $0 }
                    )
                )

                HStack {
                    Text("Интервал между нажатиями")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { viewModel.settings.doubleTapWindowMs },
                            set: { viewModel.settings.doubleTapWindowMs = $0 }
                        ),
                        in: 250...650,
                        step: 25
                    )
                    .frame(width: 170)
                    Text("\(Int(viewModel.settings.doubleTapWindowMs)) мс")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 58, alignment: .trailing)
                }

                Toggle(
                    "Открывать пустое окно по ⌥Space",
                    isOn: Binding(
                        get: { viewModel.settings.enableOptionSpaceShortcut },
                        set: { viewModel.settings.enableOptionSpaceShortcut = $0 }
                    )
                )
            }

            Section("Разрешение macOS") {
                HStack(spacing: 10) {
                    Circle()
                        .fill(hotkeyMonitor.isAccessibilityTrusted ? Color.green : Color.orange)
                        .frame(width: 9, height: 9)
                    Text(
                        hotkeyMonitor.isAccessibilityTrusted
                            ? "Универсальный доступ выдан — ⌘C + ⌘C активен"
                            : "Нужно разрешение «Универсальный доступ»"
                    )
                    Spacer()
                    if !hotkeyMonitor.isAccessibilityTrusted {
                        Button("Настройки") {
                            hotkeyMonitor.requestAccessibilityPermission()
                        }
                    }
                    Button("Проверить") {
                        hotkeyMonitor.refreshAccessibilityState()
                    }
                }
            }

            Section("Система") {
                Toggle(
                    "Запускать автоматически при входе в macOS",
                    isOn: Binding(
                        get: { viewModel.settings.launchAtLogin },
                        set: { newValue in
                            viewModel.settings.launchAtLogin = newValue
                            updateLaunchAtLogin(enabled: newValue)
                        }
                    )
                )
            }
        }
        .formStyle(.grouped)
    }

    private var languagesTab: some View {
        Form {
            Section("Умная маршрутизация") {
                Picker(
                    "Для русского по умолчанию",
                    selection: Binding(
                        get: { viewModel.settings.defaultRussianTargetCode },
                        set: { viewModel.settings.defaultRussianTargetCode = $0 }
                    )
                ) {
                    Text("🇩🇪 Немецкий (DE)").tag("de")
                    Text("🇬🇧 Английский (EN)").tag("en")
                }

                Toggle(
                    "Показывать DE + EN сразу для коротких русских фраз",
                    isOn: Binding(
                        get: { viewModel.settings.autoDualForShortRussian },
                        set: { viewModel.settings.autoDualForShortRussian = $0 }
                    )
                )

                if viewModel.settings.autoDualForShortRussian {
                    Stepper(
                        value: Binding(
                            get: { viewModel.settings.shortTextThreshold },
                            set: { viewModel.settings.shortTextThreshold = $0 }
                        ),
                        in: 40...300,
                        step: 20
                    ) {
                        HStack {
                            Text("Порог короткого текста")
                            Spacer()
                            Text("до \(viewModel.settings.shortTextThreshold) симв.")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Picker(
                    "Стратегия Apple Translation",
                    selection: Binding(
                        get: { viewModel.settings.speedMode },
                        set: { viewModel.settings.speedMode = $0 }
                    )
                ) {
                    ForEach(TranslationSpeedMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("Офлайн-пакеты Apple (DE / EN / RU)") {
                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ForEach(TranslatorViewModel.trackedCorePairs) { pair in
                    let status = viewModel.packStatuses[pair]
                    HStack {
                        Text("\(pair.source.flag) \(pair.source.shortBadge) → \(pair.target.flag) \(pair.target.shortBadge)")
                            .font(.system(.body, design: .monospaced))
                        Spacer()
                        packStatusView(status: status, pair: pair)
                    }
                }

                HStack {
                    Spacer()
                    Button("Обновить статус") {
                        Task {
                            await viewModel.refreshLanguageStatus()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var historyTab: some View {
        VStack(spacing: 10) {
            if viewModel.history.items.isEmpty {
                ContentUnavailableView(
                    "История пуста",
                    systemImage: "clock",
                    description: Text("Переведённые фразы появятся здесь автоматически.")
                )
            } else {
                List {
                    ForEach(viewModel.history.items) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(item.sourceLanguage.shortBadge) → \(item.primaryTarget.shortBadge)\(item.secondaryTarget != nil ? " + \(item.secondaryTarget!.shortBadge)" : "")")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(item.timestamp, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            Text(item.sourceText)
                                .lineLimit(1)
                                .font(.system(size: 13))
                            Text(item.primaryTranslation)
                                .lineLimit(1)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onOpenHistoryItem(item)
                        }
                    }
                }

                HStack {
                    Text("Сохранено: \(viewModel.history.items.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Очистить историю", role: .destructive) {
                        viewModel.history.clear()
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func packStatusView(status: LanguagePackStatus?, pair: LanguagePair) -> some View {
        switch status {
        case .installed:
            Label("Установлен", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        case .needsDownload:
            Button("Скачать") {
                downloadConfig = TranslationSession.Configuration(
                    source: pair.source.localeLanguage,
                    target: pair.target.localeLanguage
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        case .unsupported:
            Text("Недоступно")
                .font(.caption)
                .foregroundStyle(.secondary)
        case nil:
            ProgressView().controlSize(.small)
        }
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            statusBanner = "Автозапуск работает при запуске из папки «Программы» (/Applications)."
        }
    }
}
