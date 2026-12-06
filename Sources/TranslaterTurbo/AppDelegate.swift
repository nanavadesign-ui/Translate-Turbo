import AppKit
import SwiftUI
import TranslaterTurboCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private let history = TranslationHistoryStore()
    private let engine = AppleTranslationEngine()
    private let speechService = SpeechService()

    private lazy var viewModel = TranslatorViewModel(
        engine: engine,
        settings: settings,
        history: history
    )
    private lazy var hotkeyMonitor = GlobalHotkeyMonitor(settings: settings)
    private lazy var panelController = FloatingPanelController(
        viewModel: viewModel,
        hotkeyMonitor: hotkeyMonitor,
        speechService: speechService
    )

    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        wireCallbacks()
        _ = panelController
        hotkeyMonitor.start()

        Task {
            await viewModel.bootstrap()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyMonitor.stop()
    }

    private func wireCallbacks() {
        hotkeyMonitor.isOwnPanelFocused = { [weak self] in
            self?.panelController.isPanelKeyWindow ?? false
        }

        hotkeyMonitor.onDoubleCopyCaptured = { [weak self] text, app in
            self?.panelController.showCaptured(text: text, previousApp: app)
        }

        hotkeyMonitor.onOpenEmptyTranslator = { [weak self] app in
            self?.panelController.showManual(previousApp: app)
        }

        panelController.onOpenSettings = { [weak self] in
            self?.openSettings()
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let symbol = NSImage(systemSymbolName: "translate", accessibilityDescription: "Translater Turbo")
                ?? NSImage(systemSymbolName: "bolt.circle.fill", accessibilityDescription: "Translater Turbo")
            symbol?.isTemplate = true
            button.image = symbol
            button.toolTip = "Translater Turbo — ⌘C + ⌘C для мгновенного перевода"
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let openItem = NSMenuItem(
            title: "Открыть переводчик",
            action: #selector(openManualAction),
            keyEquivalent: " "
        )
        openItem.keyEquivalentModifierMask = [.option]
        openItem.target = self
        menu.addItem(openItem)

        let pasteboardItem = NSMenuItem(
            title: "Перевести буфер обмена",
            action: #selector(translateClipboardAction),
            keyEquivalent: ""
        )
        pasteboardItem.target = self
        menu.addItem(pasteboardItem)

        menu.addItem(.separator())

        if hotkeyMonitor.isAccessibilityTrusted {
            let status = NSMenuItem(title: "✓ Перехват ⌘C + ⌘C активен", action: nil, keyEquivalent: "")
            status.isEnabled = false
            menu.addItem(status)
        } else {
            let grant = NSMenuItem(
                title: "⚠ Включить «Универсальный доступ» для ⌘C + ⌘C...",
                action: #selector(requestAccessibilityAction),
                keyEquivalent: ""
            )
            grant.target = self
            menu.addItem(grant)
        }

        menu.addItem(.separator())

        let historyRoot = NSMenuItem(title: "Недавние переводы", action: nil, keyEquivalent: "")
        let historyMenu = NSMenu()
        if history.items.isEmpty {
            let empty = NSMenuItem(title: "Пока пусто", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            historyMenu.addItem(empty)
        } else {
            for (idx, entry) in history.items.prefix(15).enumerated() {
                let previewSource = String(entry.sourceText.prefix(28))
                let previewTarget = String(entry.primaryTranslation.prefix(28))
                let title = "\(previewSource) → \(previewTarget)"
                let item = NSMenuItem(
                    title: title,
                    action: #selector(openHistoryEntryAction(_:)),
                    keyEquivalent: ""
                )
                item.tag = idx
                item.target = self
                historyMenu.addItem(item)
            }
        }
        historyRoot.submenu = historyMenu
        menu.addItem(historyRoot)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Настройки...",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(
            title: "Выйти из Translater Turbo",
            action: #selector(quitAction),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openManualAction() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let external = (frontApp?.bundleIdentifier == Bundle.main.bundleIdentifier) ? nil : frontApp
        panelController.showManual(previousApp: external)
    }

    @objc private func translateClipboardAction() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let external = (frontApp?.bundleIdentifier == Bundle.main.bundleIdentifier) ? nil : frontApp
        if let text = NSPasteboard.general.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            panelController.showCaptured(text: text, previousApp: external)
        } else {
            panelController.showManual(previousApp: external)
        }
    }

    @objc private func requestAccessibilityAction() {
        hotkeyMonitor.requestAccessibilityPermission()
    }

    @objc private func openHistoryEntryAction(_ sender: NSMenuItem) {
        let index = sender.tag
        guard index >= 0, index < history.items.count else { return }
        let entry = history.items[index]
        viewModel.openHistoryItem(entry)
        panelController.showManual(previousApp: nil)
    }

    @objc private func openSettingsAction() {
        openSettings()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    private func openSettings() {
        if settingsWindow == nil {
            let settingsView = SettingsView(
                viewModel: viewModel,
                hotkeyMonitor: hotkeyMonitor,
                onOpenHistoryItem: { [weak self] item in
                    guard let self else { return }
                    self.viewModel.openHistoryItem(item)
                    self.panelController.showManual(previousApp: nil)
                }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 550, height: 430),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Настройки — Translater Turbo"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: settingsView)
            self.settingsWindow = window
        }

        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
