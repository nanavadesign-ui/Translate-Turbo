import AppKit
import ApplicationServices

/// Selected text of the focused UI element in the frontmost app, plus its bounds when the app reports them.
struct AccessibilitySelectionSnapshot: Sendable {
    let text: String
    /// Bounds in Quartz coordinates (origin top-left of the primary screen, y downward).
    let quartzBounds: CGRect?
}

/// Thin wrapper over the macOS Accessibility API for reading the user's current text selection in any app.
enum AccessibilitySelection {
    // MARK: - Reads that are safe off the main thread

    /// Reads the selected text of the focused element. Never touches the pasteboard.
    /// Returns `nil` when nothing is selected, the app exposes no selection, or the field is a password field.
    /// May block while the target app answers, so call it from a background task.
    static func readSnapshot() -> AccessibilitySelectionSnapshot? {
        guard let element = focusedElement(), !isSecureTextField(element) else { return nil }

        var textObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &textObj) == .success,
              let text = textObj as? String,
              !text.isEmpty
        else {
            return nil
        }

        return AccessibilitySelectionSnapshot(text: text, quartzBounds: quartzSelectionBounds(of: element))
    }

    /// Asks a Chromium / Electron app to build its accessibility tree, which these apps skip until
    /// an assistive client asks. Harmless for apps that do not know the attribute.
    static func requestManualAccessibility(forPID pid: pid_t) {
        let application = AXUIElementCreateApplication(pid)
        _ = AXUIElementSetAttributeValue(application, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    // MARK: - Main-thread helpers (screen geometry)

    /// Screen-space bounds of the active text selection in Cocoa coordinates (origin bottom-left).
    @MainActor
    static func selectionRectInCocoa() -> CGRect? {
        guard let element = focusedElement(),
              let quartzRect = quartzSelectionBounds(of: element)
        else {
            return nil
        }
        return cocoaRect(fromQuartz: quartzRect)
    }

    /// Converts AX bounds (Quartz, top-left origin) to Cocoa coordinates, dropping implausible values.
    @MainActor
    static func cocoaRect(fromQuartz quartzRect: CGRect) -> CGRect? {
        let primaryScreenHeight = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.height
            ?? NSScreen.screens.first?.frame.height
            ?? 0
        guard primaryScreenHeight > 0 else { return nil }

        let cocoaRect = CGRect(
            x: quartzRect.origin.x,
            y: primaryScreenHeight - quartzRect.maxY,
            width: quartzRect.width,
            height: quartzRect.height
        )

        guard let containingScreen = NSScreen.screens.first(where: { $0.frame.intersects(cocoaRect) }) else {
            return nil
        }

        // Ignore bogus full-window bounds occasionally returned by Electron/Chromium containers.
        if cocoaRect.width >= containingScreen.frame.width * 0.90
            && cocoaRect.height >= containingScreen.frame.height * 0.85 {
            return nil
        }

        return cocoaRect
    }

    // MARK: - Accessibility plumbing

    private static func focusedElement() -> AXUIElement? {
        guard AXIsProcessTrusted() else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedObj) == .success,
              let focusedObj,
              CFGetTypeID(focusedObj) == AXUIElementGetTypeID()
        else {
            return nil
        }
        return unsafeDowncast(focusedObj, to: AXUIElement.self)
    }

    private static func isSecureTextField(_ element: AXUIElement) -> Bool {
        var subroleObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleObj) == .success,
              let subrole = subroleObj as? String
        else {
            return false
        }
        return subrole == (kAXSecureTextFieldSubrole as String)
    }

    private static func quartzSelectionBounds(of element: AXUIElement) -> CGRect? {
        var rangeObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextRangeAttribute as CFString,
            &rangeObj
        ) == .success,
        let rangeObj
        else {
            return nil
        }

        var boundsObj: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeObj,
            &boundsObj
        ) == .success,
        let boundsObj,
        CFGetTypeID(boundsObj) == AXValueGetTypeID()
        else {
            return nil
        }

        let axValue = unsafeDowncast(boundsObj, to: AXValue.self)
        guard AXValueGetType(axValue) == .cgRect else { return nil }

        var quartzRect = CGRect.zero
        guard AXValueGetValue(axValue, .cgRect, &quartzRect),
              !quartzRect.isNull,
              !quartzRect.isInfinite,
              quartzRect.width > 0 || quartzRect.height > 0
        else {
            return nil
        }
        return quartzRect
    }
}
