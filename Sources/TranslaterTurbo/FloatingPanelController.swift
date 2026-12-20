import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Observation
import QuartzCore
import SwiftUI
import TranslaterTurboCore
import UniformTypeIdentifiers

final class TurboPanel: NSPanel {
    var onPerformClose: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func performClose(_ sender: Any?) {
        onPerformClose?()
    }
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

enum PanelPresentationMode: Equatable {
    case compact
    case full
}

@MainActor
@Observable
final class PanelFocusState {
    var focusEditorNonce: Int = 0
    var presentationMode: PanelPresentationMode = .full
    /// Word Notes replace the translator inside the same full-size panel.
    var showsNotes: Bool = false
    var notesSearchNonce: Int = 0
    var notesUndoNonce: Int = 0
    var notesDeleteNonce: Int = 0
}

private struct PanelRootView: View {
    @Bindable var viewModel: TranslatorViewModel
    let hotkeyMonitor: GlobalHotkeyMonitor
    let speechService: SpeechService
    @Bindable var focusState: PanelFocusState

    let canPasteBack: () -> Bool
    let onCopyPrimary: () -> Void
    let onCopySecondary: () -> Void
    let onPastePrimary: () -> Void
    let onPasteSecondary: () -> Void
    let onExpand: () -> Void
    let onCollapse: () -> Void
    let onOpenSettings: () -> Void
    let onOpenNotes: () -> Void
    let onCloseNotes: () -> Void
    let onOpenNote: (WordNote) -> Void
    let onExportNotes: (String, String, UTType) -> Void
    let onClose: () -> Void
    let onMeasuredBodyHeight: (CGFloat) -> Void

    var body: some View {
        switch focusState.presentationMode {
        case .compact:
            CompactTranslationCardView(
                viewModel: viewModel,
                speechService: speechService,
                onMeasuredBodyHeight: onMeasuredBodyHeight,
                onCopyPrimary: onCopyPrimary,
                onCopySecondary: onCopySecondary,
                onExpand: onExpand,
                onClose: onClose
            )
        case .full:
            ZStack {
                if focusState.showsNotes {
                    WordNotesPanelView(
                        store: viewModel.notes,
                        speechService: speechService,
                        focusState: focusState,
                        onBack: onCloseNotes,
                        onOpenNote: onOpenNote,
                        onClose: onClose,
                        onExport: onExportNotes
                    )
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                } else {
                    TranslatorWindowView(
                        viewModel: viewModel,
                        hotkeyMonitor: hotkeyMonitor,
                        speechService: speechService,
                        focusState: focusState,
                        canPasteBack: canPasteBack,
                        onCopyPrimary: onCopyPrimary,
                        onCopySecondary: onCopySecondary,
                        onPastePrimary: onPastePrimary,
                        onPasteSecondary: onPasteSecondary,
                        onOpenSettings: onOpenSettings,
                        onOpenNotes: onOpenNotes,
                        onCollapse: onCollapse,
                        onClose: onClose
                    )
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.9), value: focusState.showsNotes)
        }
    }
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
    private var preferredFullSize = NSSize(width: 640, height: 400)
    private var lastVerticalAnchor: WindowPlacementCalculator.VerticalAnchor = .topFixed
    private var userDidManuallyResizeCompact = false
    private var ignoreResignKeyUntil: Date = .distantPast
    private var pendingPresentTask: Task<Void, Never>?
    private var dismissGeneration: UInt64 = 0

    var onOpenSettings: (() -> Void)?
    var onQuitCompletely: (() -> Void)?

    init(
        viewModel: TranslatorViewModel,
        hotkeyMonitor: GlobalHotkeyMonitor,
        speechService: SpeechService
    ) {
        self.viewModel = viewModel
        self.hotkeyMonitor = hotkeyMonitor
        self.speechService = speechService

        let initialRect = NSRect(origin: .zero, size: preferredFullSize)
        self.panel = TurboPanel(
            contentRect: initialRect,
            styleMask: [.nonactivatingPanel, .borderless, .resizable],
            backing: .buffered,
            defer: false
        )

        super.init()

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
        panel.onPerformClose = { [weak self] in
            self?.dismiss()
        }

        installRootView()
        installLocalKeyMonitor()
        startCompactSizeObservation()
    }

    var isPanelKeyWindow: Bool {
        panel.isVisible && panel.isKeyWindow
    }

    func prewarmViewHierarchy() {
        if let contentView = panel.contentView {
            contentView.wantsLayer = true
            contentView.layerContentsRedrawPolicy = .onSetNeedsDisplay
            contentView.layoutSubtreeIfNeeded()
        }
        panel.layoutIfNeeded()
    }

    func showCaptured(text: String, previousApp: NSRunningApplication?) {
        pendingPresentTask?.cancel()
        pendingPresentTask = nil

        self.previousApp = previousApp
        userDidManuallyResizeCompact = false
        focusState.showsNotes = false
        let selectionRect = AccessibilitySelection.selectionRectInCocoa()
        viewModel.translateCapturedText(text)

        let desiredMode: PanelPresentationMode
        if panel.isVisible && viewModel.isPinned && focusState.presentationMode == .full {
            desiredMode = .full
        } else if viewModel.settings.quickTranslateStyle == .compactCard {
            desiredMode = .compact
        } else {
            desiredMode = .full
        }

        if desiredMode == .compact,
           viewModel.primaryTranslation.isEmpty,
           viewModel.errorMessage == nil,
           viewModel.missingPackPair == nil {
            pendingPresentTask = Task { @MainActor [weak self] in
                guard let self else { return }
                await self.viewModel.waitForCurrentTranslation(timeoutMs: 42)
                guard !Task.isCancelled else { return }
                self.present(
                    mode: .compact,
                    focusEditor: false,
                    selectionRect: selectionRect,
                    repositionIfVisible: true,
                    activateApp: false
                )
            }
        } else {
            present(
                mode: desiredMode,
                focusEditor: desiredMode == .full,
                selectionRect: selectionRect,
                repositionIfVisible: desiredMode == .compact,
                activateApp: false
            )
        }
    }

    func showManual(previousApp: NSRunningApplication?) {
        pendingPresentTask?.cancel()
        pendingPresentTask = nil

        self.previousApp = previousApp
        focusState.showsNotes = false
        ignoreResignKeyUntil = Date().addingTimeInterval(0.35)
        present(
            mode: .full,
            focusEditor: true,
            selectionRect: nil,
            repositionIfVisible: focusState.presentationMode != .full,
            activateApp: true
        )
    }

    /// Shows Word Notes inside the panel (expanding a compact card first).
    func showNotes() {
        pendingPresentTask?.cancel()
        pendingPresentTask = nil
        speechService.stop()
        ignoreResignKeyUntil = Date().addingTimeInterval(0.35)

        if panel.isVisible {
            if focusState.presentationMode == .compact {
                expandToFullMode()
            }
            focusState.showsNotes = true
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            panel.makeFirstResponder(nil)
        } else {
            let frontApp = NSWorkspace.shared.frontmostApplication
            previousApp = (frontApp?.bundleIdentifier == Bundle.main.bundleIdentifier) ? previousApp : frontApp
            focusState.showsNotes = true
            present(
                mode: .full,
                focusEditor: false,
                selectionRect: nil,
                repositionIfVisible: true,
                activateApp: true
            )
        }
    }

    func hideNotes() {
        guard focusState.showsNotes else { return }
        focusState.showsNotes = false
        focusState.focusEditorNonce &+= 1
    }

    private func openWordNote(_ note: WordNote) {
        let historyEntry = TranslationHistoryItem(
            timestamp: note.savedAt,
            sourceText: note.sourceText,
            sourceLanguage: note.sourceLanguage,
            primaryTarget: note.targetLanguage,
            primaryTranslation: note.translation
        )
        viewModel.openHistoryItem(historyEntry)
        hideNotes()
    }

    private func saveExport(text: String, suggestedName: String, contentType: UTType) {
        let savePanel = NSSavePanel()
        savePanel.title = "Export Word Notes"
        savePanel.nameFieldStringValue = suggestedName
        savePanel.allowedContentTypes = [contentType]
        savePanel.canCreateDirectories = true

        let write: (URL) -> Void = { [weak self] url in
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
                self?.viewModel.showToast("Exported \(url.lastPathComponent)")
            } catch {
                NSAlert(error: error).runModal()
            }
        }

        // A sheet keeps the panel key-able and open; a free-standing dialog would dismiss it.
        savePanel.beginSheetModal(for: panel) { response in
            guard response == .OK, let url = savePanel.url else { return }
            write(url)
        }
    }

    func expandToFullMode() {
        guard focusState.presentationMode != .full else { return }
        focusState.presentationMode = .full
        panel.minSize = NSSize(width: 420, height: 360)
        panel.maxSize = NSSize(width: 1080, height: 760)

        if let screen = panel.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            let margin: CGFloat = 20
            let targetSize = NSSize(
                width: min(preferredFullSize.width, max(420, visible.width - margin * 2)),
                height: min(preferredFullSize.height, max(360, visible.height - margin * 2))
            )
            let minX = visible.minX + margin
            let maxX = max(minX, visible.maxX - targetSize.width - margin)
            let minY = visible.minY + margin
            let maxY = max(minY, visible.maxY - targetSize.height - margin)

            let current = panel.frame
            let rawY: CGFloat = (lastVerticalAnchor == .bottomFixed)
                ? current.minY
                : (current.maxY - targetSize.height)
            let clampedOrigin = CGPoint(
                x: round(min(max(current.minX, minX), maxX)),
                y: round(min(max(rawY, minY), maxY))
            )
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                panel.animator().setFrame(NSRect(origin: clampedOrigin, size: targetSize), display: true)
            }
        }

        focusState.focusEditorNonce &+= 1
    }

    func collapseToCompactMode() {
        guard focusState.presentationMode != .compact else { return }
        preferredFullSize = panel.frame.size
        userDidManuallyResizeCompact = false
        focusState.presentationMode = .compact
        panel.minSize = NSSize(width: 220, height: 84)
        panel.maxSize = NSSize(width: 640, height: 640)

        let screen = panel.screen ?? NSScreen.main
        let screenVisible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 875)
        let targetSize = preferredCompactSize(visibleFrame: screenVisible)
        if let screen {
            let visible = screen.visibleFrame
            let margin: CGFloat = 14
            let minX = visible.minX + margin
            let maxX = max(minX, visible.maxX - targetSize.width - margin)
            let minY = visible.minY + margin
            let maxY = max(minY, visible.maxY - targetSize.height - margin)

            let current = panel.frame
            let rawY: CGFloat = (lastVerticalAnchor == .bottomFixed)
                ? current.minY
                : (current.maxY - targetSize.height)
            let clampedOrigin = CGPoint(
                x: round(min(max(current.minX, minX), maxX)),
                y: round(min(max(rawY, minY), maxY))
            )
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                panel.animator().setFrame(NSRect(origin: clampedOrigin, size: targetSize), display: true)
            }
        }

        panel.makeFirstResponder(nil)
    }

    func dismiss(animated: Bool = true) {
        pendingPresentTask?.cancel()
        pendingPresentTask = nil
        speechService.stop()

        guard panel.isVisible else {
            panel.alphaValue = 1
            return
        }

        dismissGeneration &+= 1
        let currentGen = dismissGeneration

        guard animated else {
            panel.orderOut(nil)
            panel.alphaValue = 1
            return
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.09
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.dismissGeneration == currentGen else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
            }
        })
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
        dismiss(animated: false)
        hotkeyMonitor.pasteIntoPreviousApp(text, previousApp: app)
    }

    func pasteSecondaryBack() {
        let text = viewModel.secondaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.recordCurrentInHistoryIfNeeded()
        let app = previousApp
        dismiss(animated: false)
        hotkeyMonitor.pasteIntoPreviousApp(text, previousApp: app)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard Date() >= ignoreResignKeyUntil else { return }
        guard !viewModel.isPinned else { return }
        guard panel.attachedSheet == nil else { return }
        dismiss()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        if focusState.presentationMode == .full {
            preferredFullSize = panel.frame.size
        } else {
            userDidManuallyResizeCompact = true
        }
    }

    // MARK: - Presentation & Sizing

    private func present(
        mode: PanelPresentationMode,
        focusEditor: Bool,
        selectionRect: CGRect?,
        repositionIfVisible: Bool,
        activateApp: Bool
    ) {
        let wasVisible = panel.isVisible
        focusState.presentationMode = mode

        let mouseLocation = NSEvent.mouseLocation
        let anchorScreen = selectionRect.flatMap { rect in
            NSScreen.screens.first(where: { $0.frame.intersects(rect) })
        }
        let targetScreen = anchorScreen
            ?? NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
        let screenVisible = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 875)

        let targetSize: NSSize
        if mode == .compact {
            panel.minSize = NSSize(width: 220, height: 84)
            panel.maxSize = NSSize(width: 640, height: 640)
            targetSize = preferredCompactSize(visibleFrame: screenVisible)
        } else {
            panel.minSize = NSSize(width: 420, height: 360)
            panel.maxSize = NSSize(width: 1080, height: 760)
            targetSize = preferredFullSize
        }

        if !wasVisible || repositionIfVisible {
            if let screen = targetScreen {
                let configuredPlacement = viewModel.settings.windowPlacement
                let placement: WindowPlacementMode =
                    (mode == .full && selectionRect == nil && configuredPlacement == .nearSelection)
                    ? .center
                    : configuredPlacement
                let result = WindowPlacementCalculator.computePlacement(
                    placement: placement,
                    panelSize: targetSize,
                    visibleFrame: screen.visibleFrame,
                    mouseLocation: mouseLocation,
                    selectionRect: selectionRect,
                    edgeMargin: mode == .compact ? 14 : 20,
                    selectionGap: 10
                )
                lastVerticalAnchor = result.verticalAnchor

                dismissGeneration &+= 1

                var startOrigin = result.origin
                if !wasVisible {
                    switch placement {
                    case .nearSelection:
                        startOrigin.y += (result.verticalAnchor == .bottomFixed) ? -6 : 6
                    case .smartSide:
                        let dockedOnRight = result.origin.x >= screen.visibleFrame.midX - targetSize.width * 0.5
                        startOrigin.x += dockedOnRight ? 12 : -12
                    case .topRight:
                        startOrigin.x += 12
                    case .center:
                        startOrigin.y += 6
                    }

                    panel.setFrame(NSRect(origin: startOrigin, size: targetSize), display: false)
                    panel.alphaValue = 0
                    panel.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: activateApp)

                    if let contentView = panel.contentView {
                        contentView.wantsLayer = true
                        contentView.layoutSubtreeIfNeeded()
                        if let layer = contentView.layer {
                            let bounds = contentView.bounds
                            let cx = bounds.midX
                            let cy = bounds.midY
                            var scaled = CATransform3DIdentity
                            scaled = CATransform3DTranslate(scaled, cx, cy, 0)
                            scaled = CATransform3DScale(scaled, 0.965, 0.965, 1.0)
                            scaled = CATransform3DTranslate(scaled, -cx, -cy, 0)

                            layer.removeAnimation(forKey: "turboScaleIn")
                            let spring = CASpringAnimation(keyPath: "transform")
                            spring.fromValue = scaled
                            spring.toValue = CATransform3DIdentity
                            spring.stiffness = 420
                            spring.damping = 32
                            spring.mass = 0.9
                            spring.duration = spring.settlingDuration
                            spring.fillMode = .backwards
                            layer.transform = CATransform3DIdentity
                            layer.add(spring, forKey: "turboScaleIn")
                        }
                    }

                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = 0.15
                        context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
                        panel.animator().setFrameOrigin(result.origin)
                        panel.animator().alphaValue = 1
                    }
                } else {
                    panel.alphaValue = 1
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = 0.14
                        context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                        panel.animator().setFrame(NSRect(origin: result.origin, size: targetSize), display: true)
                    }
                    panel.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: activateApp)
                }
            } else {
                dismissGeneration &+= 1
                panel.setFrame(NSRect(origin: panel.frame.origin, size: targetSize), display: false)
                panel.center()
                panel.alphaValue = 1
                panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: activateApp)
            }
        } else {
            dismissGeneration &+= 1
            panel.alphaValue = 1
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: activateApp)
        }

        if focusEditor {
            focusState.focusEditorNonce &+= 1
        } else {
            panel.makeFirstResponder(nil)
        }
    }

    private func preferredCompactSize(visibleFrame: CGRect) -> NSSize {
        if viewModel.isDualMode {
            let primarySample = viewModel.primaryTranslation.isEmpty ? viewModel.sourceText : viewModel.primaryTranslation
            let secondarySample = viewModel.secondaryTranslation.isEmpty ? viewModel.sourceText : viewModel.secondaryTranslation

            let longestSingle = max(
                measureSingleLineWidth(primarySample, fontSize: 14),
                measureSingleLineWidth(secondarySample, fontSize: 14)
            )
            let width = CompactCardSizingCalculator.preferredWidth(
                singleLineWidth: longestSingle,
                textLength: max(primarySample.count, secondarySample.count),
                containsNewline: primarySample.contains("\n") || secondarySample.contains("\n"),
                isDualMode: true,
                visibleFrame: visibleFrame
            )
            let innerWidth = width - CompactCardSizingCalculator.horizontalPadding

            let h1 = max(20, measureWrappedHeight(primarySample, width: innerWidth, fontSize: 14, lineSpacing: 3.0))
            let h2 = max(20, measureWrappedHeight(secondarySample, width: innerWidth, fontSize: 14, lineSpacing: 3.0))
            // Two 18pt language labels + 8pt row gaps + 1pt divider + vertical body padding
            let bodyContentHeight = h1 + h2 + 18 + 18 + 20 + CompactCardSizingCalculator.verticalBodyPadding
            let height = CompactCardSizingCalculator.computeHeight(
                bodyContentHeight: bodyContentHeight,
                isDualMode: true,
                hasBanner: viewModel.missingPackPair != nil,
                visibleFrame: visibleFrame
            )
            return NSSize(width: round(width), height: round(height))
        } else {
            let sampleText: String
            if !viewModel.primaryTranslation.isEmpty {
                sampleText = viewModel.primaryTranslation
            } else if viewModel.isTranslating && !viewModel.sourceText.isEmpty {
                sampleText = viewModel.sourceText
            } else if let error = viewModel.errorMessage {
                sampleText = error
            } else {
                sampleText = "No translation yet — press ⌘E to type"
            }

            let singleWidth = measureSingleLineWidth(sampleText, fontSize: 15)
            let width = CompactCardSizingCalculator.preferredWidth(
                singleLineWidth: singleWidth,
                textLength: sampleText.count,
                containsNewline: sampleText.contains("\n"),
                isDualMode: false,
                visibleFrame: visibleFrame
            )
            let innerWidth = width - CompactCardSizingCalculator.horizontalPadding
            let textHeight = max(22, measureWrappedHeight(sampleText, width: innerWidth, fontSize: 15, lineSpacing: 3.5))
            let bodyContentHeight = textHeight + CompactCardSizingCalculator.verticalBodyPadding
            let height = CompactCardSizingCalculator.computeHeight(
                bodyContentHeight: bodyContentHeight,
                isDualMode: false,
                hasBanner: viewModel.missingPackPair != nil,
                visibleFrame: visibleFrame
            )
            return NSSize(width: round(width), height: round(height))
        }
    }

    private func measureSingleLineWidth(_ text: String, fontSize: CGFloat) -> CGFloat {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let font = NSFont.systemFont(ofSize: fontSize)
        return lines.reduce(CGFloat.zero) { maxWidth, line in
            let attr = NSAttributedString(string: String(line), attributes: [.font: font])
            return max(maxWidth, attr.size().width)
        }
    }

    private func measureWrappedHeight(_ text: String, width: CGFloat, fontSize: CGFloat, lineSpacing: CGFloat) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        let attr = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: fontSize),
                .paragraphStyle: paragraph
            ]
        )
        let bounds = attr.boundingRect(
            with: NSSize(width: width, height: 1200),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(bounds.height)
    }

    private func startCompactSizeObservation() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = self.viewModel.primaryTranslation
            _ = self.viewModel.secondaryTranslation
            _ = self.viewModel.isDualMode
            _ = self.viewModel.missingPackPair
            _ = self.viewModel.errorMessage
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.focusState.presentationMode == .compact, self.panel.isVisible {
                    self.resizeCompactPanelPreservingAnchor()
                }
                self.startCompactSizeObservation()
            }
        }
    }

    private func resizeCompactPanelPreservingAnchor() {
        guard !userDidManuallyResizeCompact else { return }
        let visible = (panel.screen ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 875)
        let newSize = preferredCompactSize(visibleFrame: visible)
        applyCompactPanelSize(newSize, visibleFrame: visible)
    }

    private func updateCompactHeightFromMeasuredBody(_ bodyHeight: CGFloat) {
        guard focusState.presentationMode == .compact,
              panel.isVisible,
              !userDidManuallyResizeCompact,
              bodyHeight > 1
        else {
            return
        }

        let visible = (panel.screen ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 875)
        let desiredHeight = CompactCardSizingCalculator.computeHeight(
            bodyContentHeight: bodyHeight,
            isDualMode: viewModel.isDualMode,
            hasBanner: viewModel.missingPackPair != nil,
            visibleFrame: visible
        )

        let current = panel.frame
        guard abs(desiredHeight - current.height) > 2 else { return }
        applyCompactPanelSize(NSSize(width: current.width, height: desiredHeight), visibleFrame: visible)
    }

    private func applyCompactPanelSize(_ newSize: NSSize, visibleFrame visible: CGRect) {
        let current = panel.frame
        guard abs(newSize.width - current.width) > 2 || abs(newSize.height - current.height) > 2 else {
            return
        }

        let margin: CGFloat = 14
        let minX = visible.minX + margin
        let maxX = max(minX, visible.maxX - newSize.width - margin)
        let minY = visible.minY + margin
        let maxY = max(minY, visible.maxY - newSize.height - margin)

        let rawY: CGFloat = (lastVerticalAnchor == .bottomFixed)
            ? current.minY
            : (current.maxY - newSize.height)
        let newOrigin = CGPoint(
            x: round(min(max(current.minX, minX), maxX)),
            y: round(min(max(rawY, minY), maxY))
        )
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            panel.animator().setFrame(NSRect(origin: newOrigin, size: newSize), display: true)
        }
    }

    // MARK: - Root View & Key Events

    private func installRootView() {
        let view = PanelRootView(
            viewModel: viewModel,
            hotkeyMonitor: hotkeyMonitor,
            speechService: speechService,
            focusState: focusState,
            canPasteBack: { [weak self] in self?.previousApp != nil },
            onCopyPrimary: { [weak self] in self?.copyPrimary(closeAfter: false) },
            onCopySecondary: { [weak self] in self?.copySecondary() },
            onPastePrimary: { [weak self] in self?.pastePrimaryBack() },
            onPasteSecondary: { [weak self] in self?.pasteSecondaryBack() },
            onExpand: { [weak self] in self?.expandToFullMode() },
            onCollapse: { [weak self] in self?.collapseToCompactMode() },
            onOpenSettings: { [weak self] in self?.onOpenSettings?() },
            onOpenNotes: { [weak self] in self?.showNotes() },
            onCloseNotes: { [weak self] in self?.hideNotes() },
            onOpenNote: { [weak self] note in self?.openWordNote(note) },
            onExportNotes: { [weak self] text, name, type in
                self?.saveExport(text: text, suggestedName: name, contentType: type)
            },
            onClose: { [weak self] in self?.dismiss() },
            onMeasuredBodyHeight: { [weak self] height in
                self?.updateCompactHeightFromMeasuredBody(height)
            }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.translatesAutoresizingMaskIntoConstraints = true
        hostingView.autoresizingMask = [.width, .height]
        hostingView.safeAreaRegions = []
        hostingView.sizingOptions = []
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
        let isEditingText = (focusState.presentationMode == .full) && (panel.firstResponder is NSTextView)
        let keyCode = Int(event.keyCode)

        if focusState.presentationMode == .full && focusState.showsNotes {
            return handleNotesKeyEvent(keyCode: keyCode, mods: mods)
        }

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

        case kVK_ANSI_E:
            if mods == .command {
                if focusState.presentationMode == .compact {
                    expandToFullMode()
                } else {
                    collapseToCompactMode()
                }
                return true
            }

        case kVK_ANSI_W:
            if mods == .command {
                dismiss()
                return true
            }

        case kVK_ANSI_Q:
            if mods == .command {
                NSApp.terminate(nil)
                return true
            }
            if mods == [.command, .option] {
                onQuitCompletely?()
                return true
            }

        case kVK_ANSI_D:
            if mods == .command {
                viewModel.toggleDualMode()
                return true
            }

        case kVK_ANSI_B:
            if mods == .command {
                viewModel.toggleSaveCurrentToNotes()
                return true
            }

        case kVK_ANSI_N:
            if mods == [.command, .shift] {
                showNotes()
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

    /// Word Notes keep their own keys: Esc goes back to the translator instead of closing.
    private func handleNotesKeyEvent(keyCode: Int, mods: NSEvent.ModifierFlags) -> Bool {
        let isEditingText = panel.firstResponder is NSTextView
        switch keyCode {
        case kVK_Escape where mods.isEmpty:
            if isEditingText {
                panel.makeFirstResponder(nil)
            } else {
                hideNotes()
            }
            return true
        case kVK_ANSI_W where mods == .command:
            dismiss()
            return true
        case kVK_ANSI_F where mods == .command:
            focusState.notesSearchNonce &+= 1
            return true
        case kVK_ANSI_Z where mods == .command && !isEditingText:
            focusState.notesUndoNonce &+= 1
            return true
        case kVK_Delete, kVK_ForwardDelete:
            guard mods.isEmpty || mods == .command, !isEditingText else { return false }
            focusState.notesDeleteNonce &+= 1
            return true
        case kVK_ANSI_Comma where mods == .command:
            onOpenSettings?()
            return true
        case kVK_ANSI_Q where mods == .command:
            NSApp.terminate(nil)
            return true
        case kVK_ANSI_Q where mods == [.command, .option]:
            onQuitCompletely?()
            return true
        case kVK_ANSI_N where mods == [.command, .shift]:
            hideNotes()
            return true
        default:
            return false
        }
    }

    private func writeToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
