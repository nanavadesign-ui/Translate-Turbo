import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI
import TranslaterTurboCore

final class TurboPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class WindowDragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

struct WindowDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragNSView {
        WindowDragNSView()
    }

    func updateNSView(_ nsView: WindowDragNSView, context: Context) {}
}

@MainActor
@Observable
final class PanelFocusState {
    var focusEditorNonce: Int = 0
}

@MainActor
final class FloatingPanelController: NSObject, NSWindowDelegate {
    private let panel: TurboPanel
    private let viewModel: TranslatorViewModel
    private let hotkeyMonitor: GlobalHotkeyMonitor
    private let speechService: SpeechService
    private let focusState = PanelFocusState()

    private(set) var previousApp: NSRunningApplication?
    private var localKeyMonitor: Any?

    var onOpenSettings: (() -> Void)?

    init(
        viewModel: TranslatorViewModel,
        hotkeyMonitor: GlobalHotkeyMonitor,
        speechService: SpeechService
    ) {
        self.viewModel = viewModel
        self.hotkeyMonitor = hotkeyMonitor
        self.speechService = speechService

        let initialRect = NSRect(x: 0, y: 0, width: 480, height: 476)
        self.panel = TurboPanel(
            contentRect: initialRect,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .resizable],
            backing: .buffered,
            defer: false
        )

        super.init()

        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.minSize = NSSize(width: 420, height: 360)
        panel.maxSize = NSSize(width: 1080, height: 760)
        panel.isReleasedWhenClosed = false
        panel.delegate = self

        installRootView()
        installLocalKeyMonitor()
    }

    var isPanelKeyWindow: Bool {
        panel.isVisible && panel.isKeyWindow
    }

    func showCaptured(text: String, previousApp: NSRunningApplication?) {
        self.previousApp = previousApp
        viewModel.translateCapturedText(text)
        present(focusEditor: false)
    }

    func showManual(previousApp: NSRunningApplication?) {
        self.previousApp = previousApp
        present(focusEditor: true)
    }

    func dismiss() {
        speechService.stop()
        panel.orderOut(nil)
    }

    func copyPrimary(closeAfter: Bool) {
        let text = viewModel.primaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        writeToClipboard(text)
        viewModel.recordCurrentInHistoryIfNeeded()
        viewModel.showToast(
            viewModel.isDualMode
                ? "Copied \(viewModel.primaryTarget.shortBadge)"
                : "Translation copied"
        )
        if closeAfter {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(220))
                self?.dismiss()
            }
        }
    }

    func copySecondary() {
        let text = viewModel.secondaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let secondary = viewModel.secondaryTarget else { return }
        writeToClipboard(text)
        viewModel.recordCurrentInHistoryIfNeeded()
        viewModel.showToast("Copied \(secondary.shortBadge)")
    }

    func pastePrimaryBack() {
        let text = viewModel.primaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.recordCurrentInHistoryIfNeeded()
        let app = previousApp
        dismiss()
        hotkeyMonitor.pasteIntoPreviousApp(text, previousApp: app)
    }

    func pasteSecondaryBack() {
        let text = viewModel.secondaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.recordCurrentInHistoryIfNeeded()
        let app = previousApp
        dismiss()
        hotkeyMonitor.pasteIntoPreviousApp(text, previousApp: app)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard !viewModel.isPinned else { return }
        guard panel.attachedSheet == nil else { return }
        dismiss()
    }

    private func present(focusEditor: Bool) {
        let wasVisible = panel.isVisible

        if !wasVisible {
            let mouseLocation = NSEvent.mouseLocation
            let targetScreen = NSScreen.screens.first(where: {
                NSMouseInRect(mouseLocation, $0.frame, false)
            }) ?? NSScreen.main

            if let screen = targetScreen {
                let placement = viewModel.settings.windowPlacement
                let targetOrigin = WindowPlacementCalculator.computeOrigin(
                    placement: placement,
                    panelSize: panel.frame.size,
                    visibleFrame: screen.visibleFrame,
                    mouseLocation: mouseLocation
                )

                var startOrigin = targetOrigin
                switch placement {
                case .smartSide:
                    let dockedOnRight = targetOrigin.x >= screen.visibleFrame.midX - panel.frame.width * 0.5
                    startOrigin.x += dockedOnRight ? 14 : -14
                case .topRight:
                    startOrigin.x += 14
                case .topLeft:
                    startOrigin.x -= 14
                case .center:
                    startOrigin.y += 10
                }

                panel.setFrameOrigin(startOrigin)
                panel.alphaValue = 0
                panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: false)

                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.13
                    context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    panel.animator().setFrameOrigin(targetOrigin)
                    panel.animator().alphaValue = 1
                }
            } else {
                panel.center()
                panel.alphaValue = 1
                panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: false)
            }
        } else {
            panel.alphaValue = 1
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: false)
        }

        if focusEditor {
            focusState.focusEditorNonce &+= 1
        } else {
            panel.makeFirstResponder(nil)
        }
    }

    private func installRootView() {
        let view = TranslatorWindowView(
            viewModel: viewModel,
            hotkeyMonitor: hotkeyMonitor,
            speechService: speechService,
            focusState: focusState,
            canPasteBack: { [weak self] in self?.previousApp != nil },
            onCopyPrimary: { [weak self] in self?.copyPrimary(closeAfter: false) },
            onCopySecondary: { [weak self] in self?.copySecondary() },
            onPastePrimary: { [weak self] in self?.pastePrimaryBack() },
            onPasteSecondary: { [weak self] in self?.pasteSecondaryBack() },
            onOpenSettings: { [weak self] in self?.onOpenSettings?() },
            onClose: { [weak self] in self?.dismiss() }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView
    }

    private func installLocalKeyMonitor() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else {
                return event
            }
            return self.handlePanelKeyEvent(event) ? nil : event
        }
    }

    private func handlePanelKeyEvent(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let isEditingText = panel.firstResponder is NSTextView
        let keyCode = Int(event.keyCode)

        switch keyCode {
        case kVK_Escape:
            if mods.isEmpty {
                dismiss()
                return true
            }

        case kVK_Return, kVK_ANSI_KeypadEnter:
            if mods == .command {
                pastePrimaryBack()
                return true
            }
            if mods.isEmpty && !isEditingText {
                copyPrimary(closeAfter: true)
                return true
            }

        case kVK_Tab:
            if (mods.isEmpty && !isEditingText) || mods == .control {
                viewModel.cycleQuickTarget()
                return true
            }

        case kVK_ANSI_D:
            if mods == .command {
                viewModel.toggleDualMode()
                return true
            }

        case kVK_ANSI_S:
            if mods == .command {
                viewModel.swapLanguages()
                return true
            }

        case kVK_ANSI_1:
            if mods == .command {
                copyPrimary(closeAfter: false)
                return true
            }

        case kVK_ANSI_2:
            if mods == .command, viewModel.isDualMode {
                copySecondary()
                return true
            }

        case kVK_ANSI_C:
            if mods == [.command, .shift] {
                copyPrimary(closeAfter: false)
                return true
            }

        case kVK_ANSI_Comma:
            if mods == .command {
                onOpenSettings?()
                return true
            }

        default:
            break
        }

        return false
    }

    private func writeToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
