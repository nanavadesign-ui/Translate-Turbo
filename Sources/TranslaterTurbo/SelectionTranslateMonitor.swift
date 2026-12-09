import AppKit
import ApplicationServices
import OSLog
import TranslaterTurboCore

/// Diagnostics for the selection icon. Never logs the selected text itself, only counts and flags.
/// Read with: `log show --last 5m --predicate 'subsystem == "com.translateturbo.app"'`
private let selectionLog = Logger(subsystem: "com.translateturbo.app", category: "selection")

/// Watches for mouse-made text selections in any app and offers a small floating translate icon
/// next to the pointer — a one-handed alternative to pressing ⌘C twice.
///
/// The selected text is read through the Accessibility API, so the pasteboard is never touched.
@MainActor
final class SelectionTranslateMonitor {
    /// Called with the selected text and the app it came from when the user clicks the icon.
    var onTranslate: ((String, NSRunningApplication?) -> Void)?

    private struct MouseInput: Sendable {
        let type: NSEvent.EventType
        let clickCount: Int
        let shiftHeld: Bool
        let location: CGPoint
    }

    private let settings: AppSettings
    private let iconPanel = SelectionIconPanelController()

    private var mouseMonitor: Any?
    private var activationObserver: NSObjectProtocol?
    private var mouseDownPoint: CGPoint?
    private var probeTask: Task<Void, Never>?
    private var autoHideTask: Task<Void, Never>?
    private var pendingText: String?
    private var pendingApp: NSRunningApplication?
    private var nudgedPIDs: Set<pid_t> = []

    init(settings: AppSettings) {
        self.settings = settings
        iconPanel.onActivate = { [weak self] in self?.activateIcon() }
        iconPanel.onHoverChanged = { [weak self] isHovering in
            if isHovering {
                self?.autoHideTask?.cancel()
            } else {
                self?.scheduleAutoHide(after: .seconds(2))
            }
        }
    }

    func start() {
        guard mouseMonitor == nil else { return }
        selectionLog.notice("monitor started, enabled=\(self.settings.showSelectionTranslateIcon, privacy: .public), axTrusted=\(AXIsProcessTrusted(), privacy: .public)")

        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .rightMouseDown, .otherMouseDown, .scrollWheel]
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            // `clickCount` is only valid for click events; reading it on a scroll event raises.
            let isScroll = (event.type == .scrollWheel)
            let input = MouseInput(
                type: event.type,
                clickCount: isScroll ? 0 : event.clickCount,
                shiftHeld: event.modifierFlags.contains(.shift),
                location: NSEvent.mouseLocation
            )
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    self?.handle(input)
                }
            } else {
                Task { @MainActor in
                    self?.handle(input)
                }
            }
        }

        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismissIcon()
            }
        }
    }

    func stop() {
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
            self.activationObserver = nil
        }
        dismissIcon()
    }

    /// Hides the icon and cancels any selection check that is still in flight.
    func dismissIcon(fade: Bool = false) {
        probeTask?.cancel()
        probeTask = nil
        autoHideTask?.cancel()
        autoHideTask = nil
        pendingText = nil
        pendingApp = nil
        iconPanel.hide(fade: fade)
    }

    // MARK: - Mouse handling

    private func handle(_ input: MouseInput) {
        switch input.type {
        case .leftMouseDown:
            // A new gesture invalidates whatever the icon was offering.
            dismissIcon()
            mouseDownPoint = input.location

        case .leftMouseUp:
            let down = mouseDownPoint ?? input.location
            mouseDownPoint = nil
            let distance = SelectionGestureEvaluator.dragDistance(from: down, to: input.location)
            guard SelectionGestureEvaluator.isSelectionGesture(
                clickCount: input.clickCount,
                dragDistance: distance,
                shiftHeld: input.shiftHeld
            ) else {
                return
            }
            selectionLog.notice("selection gesture: clicks=\(input.clickCount, privacy: .public), drag=\(Int(distance), privacy: .public)pt, shift=\(input.shiftHeld, privacy: .public)")
            beginProbe(mouseDown: down, mouseUp: input.location)

        default:
            // Right/other click or scrolling moves the content away from the icon.
            dismissIcon()
        }
    }

    // MARK: - Selection probe

    private func beginProbe(mouseDown: CGPoint, mouseUp: CGPoint) {
        guard settings.showSelectionTranslateIcon,
              AXIsProcessTrusted(),
              let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.bundleIdentifier != Bundle.main.bundleIdentifier
        else {
            selectionLog.notice("probe skipped: enabled=\(self.settings.showSelectionTranslateIcon, privacy: .public), axTrusted=\(AXIsProcessTrusted(), privacy: .public), front=\(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none", privacy: .public)")
            return
        }

        probeTask?.cancel()
        probeTask = Task { @MainActor [weak self] in
            await self?.runProbe(frontApp: frontApp, mouseDown: mouseDown, mouseUp: mouseUp)
        }
    }

    /// Reads the selection shortly after the mouse is released. Apps update their accessibility
    /// state a moment later than the click, so the read is retried a couple of times.
    private func runProbe(frontApp: NSRunningApplication, mouseDown: CGPoint, mouseUp: CGPoint) async {
        var delays: [Duration] = [.milliseconds(90), .milliseconds(300)]
        var attempt = 0

        while attempt < delays.count {
            try? await Task.sleep(for: delays[attempt])
            if Task.isCancelled { return }

            let snapshot = await Task.detached(priority: .userInitiated) {
                AccessibilitySelection.readSnapshot()
            }.value
            if Task.isCancelled { return }

            let appID = frontApp.bundleIdentifier ?? "unknown"
            if let snapshot {
                let selectionRect = snapshot.quartzBounds.flatMap { AccessibilitySelection.cocoaRect(fromQuartz: $0) }
                let meaningful = SelectionGestureEvaluator.isMeaningfulText(snapshot.text)
                let near = SelectionGestureEvaluator.isSelectionNearGesture(
                    selectionRect: selectionRect,
                    mouseDown: mouseDown,
                    mouseUp: mouseUp
                )
                selectionLog.notice("attempt \(attempt, privacy: .public) in \(appID, privacy: .public): read \(snapshot.text.count, privacy: .public) chars, bounds=\(snapshot.quartzBounds != nil, privacy: .public), meaningful=\(meaningful, privacy: .public), nearGesture=\(near, privacy: .public)")
                if meaningful, near {
                    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == frontApp.processIdentifier else {
                        selectionLog.notice("front app changed during probe, icon dropped")
                        return
                    }
                    present(text: snapshot.text, app: frontApp, anchor: mouseUp, selectionRect: selectionRect)
                    return
                }
            } else {
                selectionLog.notice("attempt \(attempt, privacy: .public) in \(appID, privacy: .public): no selected text exposed")
                if SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: frontApp.bundleIdentifier) {
                    await runCopyFallback(frontApp: frontApp, anchor: mouseUp)
                    return
                }
            }

            if snapshot == nil, attempt == 0, requestManualAccessibilityIfNeeded(for: frontApp) {
                // Chromium / Electron apps only expose text after being asked; give them time to build the tree.
                delays.append(.milliseconds(900))
            }
            attempt += 1
        }
    }

    /// For apps whose selection is invisible to Accessibility (browsers, Telegram): copy it with ⌘C and restore the clipboard.
    /// The icon only appears if the app really copied something, so drags that select nothing show nothing.
    private func runCopyFallback(frontApp: NSRunningApplication, anchor: CGPoint) async {
        // ⌘-, ⌃- or ⌥-clicks are not text selections (they open links, context actions, …).
        guard NSEvent.modifierFlags.intersection([.command, .control, .option]).isEmpty else {
            selectionLog.notice("copy fallback skipped: modifier key held")
            return
        }

        let text = await SelectionClipboardReader.copySelectedText()
        if Task.isCancelled { return }

        guard let text, SelectionGestureEvaluator.isMeaningfulText(text) else { return }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == frontApp.processIdentifier else {
            selectionLog.notice("front app changed during copy fallback, icon dropped")
            return
        }
        present(text: text, app: frontApp, anchor: anchor, selectionRect: nil)
    }

    /// Returns `true` the first time a non-Apple app is asked to enable its accessibility tree.
    private func requestManualAccessibilityIfNeeded(for app: NSRunningApplication) -> Bool {
        guard let bundleID = app.bundleIdentifier, !bundleID.hasPrefix("com.apple.") else { return false }
        let pid = app.processIdentifier
        guard nudgedPIDs.insert(pid).inserted else { return false }

        Task.detached(priority: .utility) {
            AccessibilitySelection.requestManualAccessibility(forPID: pid)
        }
        return true
    }

    // MARK: - Icon lifecycle

    private func present(text: String, app: NSRunningApplication, anchor: CGPoint, selectionRect: CGRect?) {
        let screen = NSScreen.screens.first(where: { NSMouseInRect(anchor, $0.frame, false) }) ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else { return }

        let side = SelectionIconPanelController.panelSide
        let origin = SelectionIconPlacementCalculator.origin(
            anchor: anchor,
            selectionRect: selectionRect,
            iconSize: CGSize(width: side, height: side),
            visibleFrame: visibleFrame,
            // The visible circle is inset 6pt inside the window, so these gaps leave ≈10pt / ≈6pt around it.
            horizontalOffset: 4,
            verticalGap: 0,
            edgeMargin: 4
        )

        selectionLog.notice("showing icon at (\(Int(origin.x), privacy: .public), \(Int(origin.y), privacy: .public)), anchor (\(Int(anchor.x), privacy: .public), \(Int(anchor.y), privacy: .public)), screen \(Int(visibleFrame.width), privacy: .public)x\(Int(visibleFrame.height), privacy: .public)")
        pendingText = text
        pendingApp = app
        iconPanel.show(at: origin)
        scheduleAutoHide(after: .seconds(6))
    }

    private func scheduleAutoHide(after delay: Duration) {
        autoHideTask?.cancel()
        autoHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.dismissIcon(fade: true)
        }
    }

    private func activateIcon() {
        guard let text = pendingText else { return }
        let app = pendingApp
        dismissIcon()
        onTranslate?(text, app)
    }
}
