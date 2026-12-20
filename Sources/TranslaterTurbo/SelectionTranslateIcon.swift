import AppKit
import Observation
import SwiftUI

// MARK: - Panel (never takes focus, so the selection in the source app survives the click)

final class SelectionIconPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - View

@MainActor
@Observable
final class SelectionIconModel {
    var isHovering = false
}

private struct SelectionIconButtonStyle: ButtonStyle {
    let isHovering: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        let accent = BrandTheme.accent(for: colorScheme)
        let ring = isHovering
            ? accent.opacity(0.85)
            : (colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.13))

        ZStack {
            Circle()
                .fill(.regularMaterial)
                .overlay(
                    Circle()
                        .fill(Color(nsColor: .windowBackgroundColor).opacity(colorScheme == .dark ? 0.45 : 0.72))
                )
            Circle()
                .strokeBorder(ring, lineWidth: isHovering ? 1.3 : 0.85)
            BrandMarkView(size: 12.5)
        }
        .frame(width: 28, height: 28)
        .shadow(
            color: (isHovering ? accent.opacity(0.28) : .black.opacity(0.20)),
            radius: isHovering ? 8 : 5,
            y: 2.5
        )
        .scaleEffect(reduceMotion ? 1 : (isPressed ? 0.94 : (isHovering ? 1.07 : 1)))
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.72), value: isHovering)
        .animation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.8), value: isPressed)
        // 40×40 hit area around the 28pt visible circle: easy to land on with one hand.
        .frame(width: SelectionIconPanelController.panelSide, height: SelectionIconPanelController.panelSide)
        .contentShape(Circle())
    }
}

struct SelectionIconView: View {
    let model: SelectionIconModel
    let onTap: () -> Void

    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            Color.clear
        }
        .buttonStyle(SelectionIconButtonStyle(isHovering: model.isHovering))
        // Fade-in is driven by the window's alpha (AppKit); SwiftUI only adds the small pop.
        // That way the icon can never get stuck invisible if `onAppear` is delayed in a non-key panel.
        .scaleEffect(reduceMotion || appeared ? 1 : 0.7)
        .accessibilityLabel("Translate selected text")
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.1) : .spring(response: 0.24, dampingFraction: 0.78)) {
                appeared = true
            }
        }
    }
}

/// Hosting view that reacts to the very first click (the panel is never key) and reports hover
/// even while Translate Turbo is not the active app.
final class SelectionIconHostingView: NSHostingView<SelectionIconView> {
    var onHoverChanged: ((Bool) -> Void)?
    private var hoverTrackingArea: NSTrackingArea?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onHoverChanged?(false)
    }
}

// MARK: - Controller

@MainActor
final class SelectionIconPanelController {
    /// Window side; the visible circle is 28pt, the rest is shadow room and extra hit area.
    static let panelSide: CGFloat = 40

    var onActivate: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?

    private let panel: SelectionIconPanel
    private let model = SelectionIconModel()
    private var fadeToken = 0

    init() {
        panel = SelectionIconPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelSide, height: Self.panelSide),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    var isVisible: Bool { panel.isVisible }

    /// Shows the icon with its window's bottom-left corner at `origin` (Cocoa coordinates).
    func show(at origin: CGPoint) {
        fadeToken &+= 1
        model.isHovering = false

        // A fresh hosting view per presentation replays the small appear animation.
        let view = SelectionIconHostingView(
            rootView: SelectionIconView(model: model, onTap: { [weak self] in self?.onActivate?() })
        )
        view.sizingOptions = []
        view.safeAreaRegions = []
        view.onHoverChanged = { [weak self] hovering in
            self?.model.isHovering = hovering
            self?.onHoverChanged?(hovering)
        }
        panel.contentView = view
        panel.setFrame(NSRect(x: origin.x, y: origin.y, width: Self.panelSide, height: Self.panelSide), display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        let token = fadeToken
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // Safety net: whatever the animation did, a freshly shown icon ends fully opaque.
                guard let self, self.fadeToken == token else { return }
                self.panel.alphaValue = 1
            }
        }
    }

    func hide(fade: Bool) {
        fadeToken &+= 1
        guard panel.isVisible else { return }

        guard fade else {
            panel.orderOut(nil)
            return
        }

        let token = fadeToken
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.fadeToken == token else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
            }
        }
    }
}
