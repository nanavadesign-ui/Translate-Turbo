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
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDockVisibility()
        setupMainMenu()

        setupStatusItem()
        wireCallbacks()
        _ = panelController
        hotkeyMonitor.start()

        Task {
            await viewModel.bootstrap()
        }

        if !settings.hasCompletedOnboarding {
            openOnboarding()
        } else if !wasLaunchedAsLoginItem() {
            DispatchQueue.main.async { [weak self] in
                self?.panelController.showManual(previousApp: nil)
            }
        }
    }

    private func wasLaunchedAsLoginItem() -> Bool {
        if CommandLine.arguments.contains("--background") {
            return true
        }
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication),
              let prop = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData)) else {
            return false
        }
        return prop.enumCodeValue == DescType(keyAELaunchedAsLogInItem)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !settings.hasCompletedOnboarding {
            openOnboarding()
        } else {
            panelController.showManual(previousApp: nil)
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyMonitor.stop()
    }

    private func applyDockVisibility() {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // Application Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "About Translate Turbo",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        let hideItem = NSMenuItem(
            title: "Hide Translate Turbo",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        hideItem.target = NSApp
        appMenu.addItem(hideItem)

        let hideOthersItem = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        hideOthersItem.target = NSApp
        appMenu.addItem(hideOthersItem)

        let showAllItem = NSMenuItem(
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        showAllItem.target = NSApp
        appMenu.addItem(showAllItem)
        appMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Translate Turbo",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApp
        appMenu.addItem(quitItem)

        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // File Menu
        let fileMenuItem = NSMenuItem(title: "File", action: nil, keyEquivalent: "")
        let fileMenu = NSMenu(title: "File")

        let openItem = NSMenuItem(
            title: "Open Translator",
            action: #selector(openManualAction),
            keyEquivalent: " "
        )
        openItem.keyEquivalentModifierMask = [.option]
        openItem.target = self
        fileMenu.addItem(openItem)

        fileMenu.addItem(.separator())

        let closeItem = NSMenuItem(
            title: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        fileMenu.addItem(closeItem)

        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // Edit Menu (enables ⌘Z / ⌘X / ⌘C / ⌘V / ⌘A inside all windows)
        let editMenuItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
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
            let brandMenuIcon: NSImage?
            if let iconURL = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
               let loaded = NSImage(contentsOf: iconURL) {
                loaded.size = NSSize(width: 18, height: 18)
                loaded.isTemplate = true
                brandMenuIcon = loaded
            } else {
                brandMenuIcon = NSImage(systemSymbolName: "translate", accessibilityDescription: "Translate Turbo")
                    ?? NSImage(systemSymbolName: "bolt.circle.fill", accessibilityDescription: "Translate Turbo")
                brandMenuIcon?.isTemplate = true
            }
            button.image = brandMenuIcon
            button.toolTip = "Translate Turbo — Double-press ⌘C to translate"
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let openItem = NSMenuItem(
            title: "Open Translator",
            action: #selector(openManualAction),
            keyEquivalent: " "
        )
        openItem.keyEquivalentModifierMask = [.option]
        openItem.target = self
        menu.addItem(openItem)

        let pasteboardItem = NSMenuItem(
            title: "Translate Clipboard",
            action: #selector(translateClipboardAction),
            keyEquivalent: ""
        )
        pasteboardItem.target = self
        menu.addItem(pasteboardItem)

        menu.addItem(.separator())

        if hotkeyMonitor.isAccessibilityTrusted {
            let title = hotkeyMonitor.isCaptureActive
                ? "✓ ⌘C + ⌘C Capture Active"
                : "⏳ ⌘C + ⌘C Capture Starting..."
            let status = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            status.isEnabled = false
            menu.addItem(status)
        } else {
            let grant = NSMenuItem(
                title: "⚠ Enable Accessibility for ⌘C + ⌘C...",
                action: #selector(requestAccessibilityAction),
                keyEquivalent: ""
            )
            grant.target = self
            menu.addItem(grant)
        }

        menu.addItem(.separator())

        let historyRoot = NSMenuItem(title: "Recent Translations", action: nil, keyEquivalent: "")
        let historyMenu = NSMenu()
        if history.items.isEmpty {
            let empty = NSMenuItem(title: "Empty", action: nil, keyEquivalent: "")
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

        let onboardingItem = NSMenuItem(
            title: "Setup Guide...",
            action: #selector(openOnboardingAction),
            keyEquivalent: ""
        )
        onboardingItem.target = self
        menu.addItem(onboardingItem)

        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(
            title: "Quit Translate Turbo",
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

    @objc private func openOnboardingAction() {
        openOnboarding()
    }

    @objc private func openSettingsAction() {
        openSettings()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    private func openOnboarding() {
        if onboardingWindow == nil {
            let onboardingView = OnboardingView(
                viewModel: viewModel,
                hotkeyMonitor: hotkeyMonitor,
                onFinish: { [weak self] in
                    self?.onboardingWindow?.close()
                }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 610, height: 555),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Welcome — Translate Turbo"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: onboardingView)
            self.onboardingWindow = window
        }

        onboardingWindow?.center()
        onboardingWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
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
                },
                onOpenOnboarding: { [weak self] in
                    self?.openOnboarding()
                },
                onDockVisibilityChanged: { [weak self] _ in
                    self?.applyDockVisibility()
                }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 485),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Settings — Translate Turbo"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: settingsView)
            self.settingsWindow = window
        }

        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
