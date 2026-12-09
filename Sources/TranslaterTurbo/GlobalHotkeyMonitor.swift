import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import Observation
import TranslaterTurboCore

@MainActor
@Observable
final class GlobalHotkeyMonitor {
    private(set) var isAccessibilityTrusted: Bool = AXIsProcessTrusted()
    private(set) var isCaptureActive: Bool = false

    var onDoubleCopyCaptured: ((String, NSRunningApplication?) -> Void)?
    var onOpenEmptyTranslator: ((NSRunningApplication?) -> Void)?
    var isOwnPanelFocused: (() -> Bool)?
    /// Fires on every non-modifier key press, before any shortcut logic. Used to dismiss transient UI.
    var onAnyKeyDown: (() -> Void)?

    private let settings: AppSettings
    private var detector: DoubleTapDetector
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fallbackMonitor: Any?
    private var permissionTimer: Timer?
    private var accessibilityObserver: NSObjectProtocol?
    private var activationObserver: NSObjectProtocol?
    private var changeCountAtFirstCopy: Int = 0
    private var captureTask: Task<Void, Never>?

    init(settings: AppSettings) {
        self.settings = settings
        self.detector = DoubleTapDetector(windowSeconds: settings.doubleTapWindowMs / 1000.0)
    }

    func start() {
        registerObservers()
        refreshAccessibilityState()
    }

    func stop() {
        captureTask?.cancel()
        permissionTimer?.invalidate()
        permissionTimer = nil
        removeObservers()
        removeEventTap()
        removeFallbackMonitor()
        isCaptureActive = false
    }

    func refreshAccessibilityState() {
        let trusted = AXIsProcessTrusted()
        if trusted != isAccessibilityTrusted {
            isAccessibilityTrusted = trusted
        }

        if trusted {
            installEventTapIfNeeded()
            if eventTap == nil {
                installFallbackMonitorIfNeeded()
                startPermissionPolling()
            } else {
                removeFallbackMonitor()
                permissionTimer?.invalidate()
                permissionTimer = nil
            }
            isCaptureActive = (eventTap != nil || fallbackMonitor != nil)
        } else {
            removeEventTap()
            removeFallbackMonitor()
            isCaptureActive = false
            startPermissionPolling()
        }
    }

    func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshAccessibilityState()
        if !isAccessibilityTrusted {
            openAccessibilitySettings()
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func pasteIntoPreviousApp(_ text: String, previousApp: NSRunningApplication?) {
        let cleaned = text
        guard !cleaned.isEmpty else { return }

        detector.reset()
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(cleaned, forType: .string)

        if let previousApp, !previousApp.isTerminated {
            previousApp.activate(options: [])
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(75))
            Self.postSyntheticPaste()
        }
    }

    private func registerObservers() {
        if accessibilityObserver == nil {
            accessibilityObserver = DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name("com.apple.accessibility.api"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshAccessibilityState()
                    try? await Task.sleep(for: .milliseconds(250))
                    self?.refreshAccessibilityState()
                }
            }
        }

        if activationObserver == nil {
            activationObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshAccessibilityState()
                }
            }
        }
    }

    private func removeObservers() {
        if let accessibilityObserver {
            DistributedNotificationCenter.default().removeObserver(accessibilityObserver)
            self.accessibilityObserver = nil
        }
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
            self.activationObserver = nil
        }
    }

    private func startPermissionPolling() {
        guard permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAccessibilityState()
            }
        }
    }

    private func installEventTapIfNeeded() {
        guard eventTap == nil else { return }

        let eventMask = (1 << CGEventType.keyDown.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let monitor = Unmanaged<GlobalHotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if Thread.isMainThread {
                        MainActor.assumeIsolated {
                            monitor.reenableEventTap()
                        }
                    } else {
                        Task { @MainActor in
                            monitor.reenableEventTap()
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }

                guard type == .keyDown else {
                    return Unmanaged.passUnretained(event)
                }

                let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
                let isAutoRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                let flags = event.flags
                let timestamp = ProcessInfo.processInfo.systemUptime
                let isSynthetic = event.getIntegerValueField(.eventSourceUserData) == SyntheticEvent.marker

                if Thread.isMainThread {
                    let consume = MainActor.assumeIsolated {
                        monitor.handleKeyDown(
                            keyCode: keyCode,
                            flags: flags,
                            isAutoRepeat: isAutoRepeat,
                            timestamp: timestamp,
                            isSynthetic: isSynthetic
                        )
                    }
                    return consume ? nil : Unmanaged.passUnretained(event)
                } else {
                    Task { @MainActor in
                        _ = monitor.handleKeyDown(
                            keyCode: keyCode,
                            flags: flags,
                            isAutoRepeat: isAutoRepeat,
                            timestamp: timestamp,
                            isSynthetic: isSynthetic
                        )
                    }
                    return Unmanaged.passUnretained(event)
                }
            },
            userInfo: userInfo
        ) else {
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
    }

    private func installFallbackMonitorIfNeeded() {
        guard fallbackMonitor == nil else { return }
        fallbackMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let flags = Self.cgFlags(from: event.modifierFlags)
            let isAutoRepeat = event.isARepeat
            let timestamp = ProcessInfo.processInfo.systemUptime
            let isSynthetic = event.cgEvent?.getIntegerValueField(.eventSourceUserData) == SyntheticEvent.marker
            Task { @MainActor [weak self] in
                _ = self?.handleKeyDown(
                    keyCode: keyCode,
                    flags: flags,
                    isAutoRepeat: isAutoRepeat,
                    timestamp: timestamp,
                    isSynthetic: isSynthetic
                )
            }
        }
    }

    private func removeFallbackMonitor() {
        if let fallbackMonitor {
            NSEvent.removeMonitor(fallbackMonitor)
            self.fallbackMonitor = nil
        }
    }

    private func removeEventTap() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            eventTap = nil
        }
    }

    private func reenableEventTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    private func handleKeyDown(
        keyCode: UInt16,
        flags: CGEventFlags,
        isAutoRepeat: Bool,
        timestamp: TimeInterval,
        isSynthetic: Bool = false
    ) -> Bool {
        // Keystrokes Translate Turbo posts itself (the selection-icon ⌘C) must never count as the user's double ⌘C.
        if isSynthetic { return false }

        onAnyKeyDown?()

        let relevantMask: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
        let masked = flags.intersection(relevantMask)
        let isCommandOnly = (masked == .maskCommand)
        let isOptionOnly = (masked == .maskAlternate)

        if settings.enableOptionSpaceShortcut,
           !isAutoRepeat,
           keyCode == UInt16(kVK_Space),
           isOptionOnly {
            detector.reset()
            let frontApp = frontmostExternalApp()
            onOpenEmptyTranslator?(frontApp)
            return true
        }

        guard settings.enableDoubleCopy else {
            detector.reset()
            return false
        }

        if isOwnPanelFocused?() == true {
            detector.reset()
            return false
        }

        detector.windowSeconds = settings.doubleTapWindowMs / 1000.0
        let action = detector.process(
            DoubleTapDetector.KeyEventInfo(
                keyCode: keyCode,
                isCommandOnly: isCommandOnly,
                isAutoRepeat: isAutoRepeat,
                timestamp: timestamp
            )
        )

        switch action {
        case .ignore:
            return false
        case .firstCopy:
            changeCountAtFirstCopy = NSPasteboard.general.changeCount
            return false
        case .triggerDoubleCopy:
            let frontApp = frontmostExternalApp()
            let baselineCount = changeCountAtFirstCopy
            captureClipboardAndTrigger(baselineChangeCount: baselineCount, frontApp: frontApp)
            return false
        }
    }

    private func frontmostExternalApp() -> NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return nil
        }
        return app
    }

    private func captureClipboardAndTrigger(baselineChangeCount: Int, frontApp: NSRunningApplication?) {
        captureTask?.cancel()
        captureTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let pasteboard = NSPasteboard.general

            if pasteboard.changeCount == baselineChangeCount {
                for delayMs in [3, 4, 6, 8, 10, 14, 18, 22] {
                    try? await Task.sleep(for: .milliseconds(delayMs))
                    if Task.isCancelled { return }
                    if pasteboard.changeCount != baselineChangeCount {
                        break
                    }
                }
            }

            if let text = pasteboard.string(forType: .string),
               !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.onDoubleCopyCaptured?(text, frontApp)
            } else {
                self.onOpenEmptyTranslator?(frontApp)
            }
        }
    }

    private static func cgFlags(from modifierFlags: NSEvent.ModifierFlags) -> CGEventFlags {
        var flags: CGEventFlags = []
        if modifierFlags.contains(.command) { flags.insert(.maskCommand) }
        if modifierFlags.contains(.shift) { flags.insert(.maskShift) }
        if modifierFlags.contains(.control) { flags.insert(.maskControl) }
        if modifierFlags.contains(.option) { flags.insert(.maskAlternate) }
        return flags
    }

    private static func postSyntheticPaste() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
