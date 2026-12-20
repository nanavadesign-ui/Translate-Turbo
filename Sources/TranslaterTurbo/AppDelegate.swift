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
        history: history,
        cacheStore: TranslationCacheDiskStore.defaultStore()
    )
    private lazy var hotkeyMonitor = GlobalHotkeyMonitor(settings: settings)
    private lazy var selectionMonitor = SelectionTranslateMonitor(settings: settings)
    private lazy var panelController = FloatingPanelController(
        viewModel: viewModel,
        hotkeyMonitor: hotkeyMonitor,
        speechService: speechService
    )

    private var statusItem: NSStatusItem?
    private var appMenu: NSMenu?
    private var quitAppMenuItem: NSMenuItem?
    private var quitCompletelyAppMenuItem: NSMenuItem?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var allowRealTermination = false
    private var isHiddenToBackground = false
    private var terminationSignalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchedInBackground = wasLaunchedAsLoginItem()
        if launchedInBackground {
            isHiddenToBackground = true
            NSApp.setActivationPolicy(.accessory)
        } else {
            applyDockVisibility()
        }

        setupMainMenu()
        setupStatusItem()
        wireCallbacks()
        _ = panelController
        hotkeyMonitor.start()
        selectionMonitor.start()

        LaunchAgentManager.syncOnLaunch(enabled: settings.launchAtLogin)
        registerSystemNotifications()
        installTerminationSignalHandler()

        Task {
            await viewModel.bootstrap()
        }

        DispatchQueue.main.async { [weak self] in
            self?.panelController.prewarmViewHierarchy()
        }

        if !settings.hasCompletedOnboarding {
            if launchedInBackground {
                restoreFromBackgroundIfNeeded()
            }
            openOnboarding()
        } else if !launchedInBackground {
            DispatchQueue.main.async { [weak self] in
                self?.panelController.showManual(previousApp: nil)
            }
        }
    }

    /// The installer and launchd stop the app with SIGTERM. Save notes, history and cache first,
    /// so an update never loses the words saved a moment ago.
    private func installTerminationSignalHandler() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { [weak self] in
            self?.viewModel.flushPersistence()
            exit(0)
        }
        source.resume()
        terminationSignalSource = source
    }

    private func registerSystemNotifications() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemPowerOff(_:)),
            name: NSWorkspace.willPowerOffNotification,
            object: nil
        )
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleDistributedReopen(_:)),
            name: .translateTurboReopenWindow,
            object: nil
        )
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
        handleUserReopen()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if allowRealTermination || !settings.keepRunningInBackground || isSystemInitiatedQuit() {
            return .terminateNow
        }

        hideToBackground()
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        viewModel.flushPersistence()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        selectionMonitor.stop()
        hotkeyMonitor.stop()
    }

    private func handleUserReopen() {
        restoreFromBackgroundIfNeeded()
        if !settings.hasCompletedOnboarding {
            openOnboarding()
        } else {
            panelController.showManual(previousApp: nil)
        }
    }

    private func isSystemInitiatedQuit() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEQuitApplication),
              let reason = event.paramDescriptor(forKeyword: AEKeyword(0x7768_793F)) else {
            return false
        }
        // 'logo', 'rlgo', 'rest', 'shut'
        let systemReasons: Set<DescType> = [0x6C6F_676F, 0x726C_676F, 0x7265_7374, 0x7368_7574]
        return systemReasons.contains(reason.enumCodeValue)
    }

    private func hideToBackground() {
        isHiddenToBackground = true
        selectionMonitor.dismissIcon()
        panelController.dismiss(animated: false)
        settingsWindow?.orderOut(nil)
        onboardingWindow?.orderOut(nil)
        aboutWindow?.orderOut(nil)
        NSApp.hide(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    private func restoreFromBackgroundIfNeeded() {
        guard isHiddenToBackground else { return }
        isHiddenToBackground = false
        applyDockVisibility()
    }

    @objc private func handleSystemPowerOff(_ notification: Notification) {
        allowRealTermination = true
    }

    @objc private func handleDistributedReopen(_ notification: Notification) {
        handleUserReopen()
    }

    private func applyDockVisibility() {
        guard !isHiddenToBackground else { return }
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // Application Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let aboutItem = NSMenuItem(
            title: "About Translate Turbo",
            action: #selector(openAboutAction),
            keyEquivalent: ""
        )
        aboutItem.target = self
        appMenu.addItem(aboutItem)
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

        let hideOnQuitItem = NSMenuItem(
            title: "Hide to Background",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        hideOnQuitItem.target = NSApp
        appMenu.addItem(hideOnQuitItem)
        self.quitAppMenuItem = hideOnQuitItem

        let quitCompletelyItem = NSMenuItem(
            title: "Quit Completely",
            action: #selector(quitCompletelyAction),
            keyEquivalent: "q"
        )
        quitCompletelyItem.keyEquivalentModifierMask = [.command, .option]
        quitCompletelyItem.target = self
        appMenu.addItem(quitCompletelyItem)
        self.quitCompletelyAppMenuItem = quitCompletelyItem

        appMenu.delegate = self
        self.appMenu = appMenu
        updateAppQuitMenuItems()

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

        let notesFileItem = NSMenuItem(
            title: "Word Notes",
            action: #selector(openNotesAction),
            keyEquivalent: "n"
        )
        notesFileItem.keyEquivalentModifierMask = [.command, .shift]
        notesFileItem.target = self
        fileMenu.addItem(notesFileItem)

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

        hotkeyMonitor.onAnyKeyDown = { [weak self] in
            self?.selectionMonitor.dismissIcon()
        }

        selectionMonitor.onTranslate = { [weak self] text, app in
            self?.panelController.showCaptured(text: text, previousApp: app)
        }

        panelController.onOpenSettings = { [weak self] in
            self?.openSettings()
        }

        panelController.onQuitCompletely = { [weak self] in
            self?.quitCompletelyAction()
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
        if menu === appMenu {
            updateAppQuitMenuItems()
            return
        }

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
                ? "✓ Background Active (⌘C + ⌘C)"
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

        let notesCount = viewModel.notes.notes.count
        let notesItem = NSMenuItem(
            title: notesCount > 0 ? "Word Notes (\(notesCount))…" : "Word Notes…",
            action: #selector(openNotesAction),
            keyEquivalent: ""
        )
        notesItem.target = self
        menu.addItem(notesItem)

        menu.addItem(.separator())

        let onboardingItem = NSMenuItem(
            title: "Setup Guide...",
            action: #selector(openOnboardingAction),
            keyEquivalent: ""
        )
        onboardingItem.target = self
        menu.addItem(onboardingItem)

        let aboutItem = NSMenuItem(
            title: "About Translate Turbo",
            action: #selector(openAboutAction),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitTitle = settings.keepRunningInBackground ? "Quit Completely" : "Quit Translate Turbo"
        let quitItem = NSMenuItem(
            title: quitTitle,
            action: #selector(quitCompletelyAction),
            keyEquivalent: "q"
        )
        quitItem.keyEquivalentModifierMask = settings.keepRunningInBackground ? [.command, .option] : [.command]
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func updateAppQuitMenuItems() {
        if settings.keepRunningInBackground {
            quitAppMenuItem?.title = "Hide to Background"
            quitCompletelyAppMenuItem?.isHidden = false
        } else {
            quitAppMenuItem?.title = "Quit Translate Turbo"
            quitCompletelyAppMenuItem?.isHidden = true
        }
    }

    @objc private func openManualAction() {
        restoreFromBackgroundIfNeeded()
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
        restoreFromBackgroundIfNeeded()
        let entry = history.items[index]
        viewModel.openHistoryItem(entry)
        panelController.showManual(previousApp: nil)
    }

    @objc private func openNotesAction() {
        openNotes()
    }

    private func openNotes() {
        restoreFromBackgroundIfNeeded()
        panelController.showNotes()
    }

    @objc private func openOnboardingAction() {
        openOnboarding()
    }

    @objc private func openAboutAction() {
        openAbout()
    }

    @objc private func openSettingsAction() {
        openSettings()
    }

    @objc private func quitCompletelyAction() {
        allowRealTermination = true
        NSApp.terminate(nil)
    }

    private func openOnboarding() {
        restoreFromBackgroundIfNeeded()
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
        restoreFromBackgroundIfNeeded()
        if settingsWindow == nil {
            let settingsView = SettingsView(
                viewModel: viewModel,
                hotkeyMonitor: hotkeyMonitor,
                onOpenHistoryItem: { [weak self] item in
                    guard let self else { return }
                    self.restoreFromBackgroundIfNeeded()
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
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 535),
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

    private func openAbout() {
        restoreFromBackgroundIfNeeded()
        if aboutWindow == nil {
            let aboutView = AboutView { [weak self] in
                self?.aboutWindow?.close()
                self?.openSettings()
            }
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 360),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "About — Translate Turbo"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: aboutView)
            self.aboutWindow = window
        }

        aboutWindow?.center()
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
