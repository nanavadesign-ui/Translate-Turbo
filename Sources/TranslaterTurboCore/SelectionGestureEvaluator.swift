import CoreGraphics
import Foundation

/// Pure rules that decide whether a mouse gesture plausibly produced a text selection
/// worth offering the floating translate icon for.
public enum SelectionGestureEvaluator {
    /// Minimum pointer travel (in points) between mouse-down and mouse-up to count as a drag-selection.
    public static let minimumDragDistance: CGFloat = 6

    /// How far (in points) a selection's bounds may be from the mouse-down / mouse-up point
    /// and still be considered "the selection the user just made".
    public static let proximityTolerance: CGFloat = 40

    /// `true` for gestures that typically create or extend a text selection:
    /// double/triple click (word / paragraph), click-drag, or shift-click.
    public static func isSelectionGesture(clickCount: Int, dragDistance: CGFloat, shiftHeld: Bool) -> Bool {
        clickCount >= 2 || dragDistance >= minimumDragDistance || shiftHeld
    }

    public static func dragDistance(from start: CGPoint, to end: CGPoint) -> CGFloat {
        hypot(end.x - start.x, end.y - start.y)
    }

    /// Selections made of whitespace or punctuation only are not worth translating.
    public static func isMeaningfulText(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }

    /// Guards against stale selections: dragging a window or a scroll bar while some old
    /// selection still exists must not pop the icon up. When the app reports no bounds,
    /// the check cannot be made and the selection is accepted.
    public static func isSelectionNearGesture(
        selectionRect: CGRect?,
        mouseDown: CGPoint,
        mouseUp: CGPoint,
        tolerance: CGFloat = proximityTolerance
    ) -> Bool {
        guard let selectionRect else { return true }
        let expanded = selectionRect.insetBy(dx: -tolerance, dy: -tolerance)
        return expanded.contains(mouseDown) || expanded.contains(mouseUp)
    }
}
