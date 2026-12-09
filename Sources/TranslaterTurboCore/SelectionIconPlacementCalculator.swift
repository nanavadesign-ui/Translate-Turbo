import CoreGraphics
import Foundation

/// Computes where the small floating translate icon sits relative to the pointer and the selection.
/// All coordinates are Cocoa screen coordinates (origin bottom-left, y grows upward).
public enum SelectionIconPlacementCalculator {
    /// Selections taller than this are treated as multi-line.
    static let multiLineHeightThreshold: CGFloat = 36
    /// Half the height of a typical text line, used when no selection bounds are known.
    static let assumedHalfLineHeight: CGFloat = 10

    /// - Parameters:
    ///   - anchor: Pointer position at mouse-up.
    ///   - selectionRect: Bounds of the selection, if the app reports them.
    ///   - iconSize: Size of the icon's window.
    ///   - visibleFrame: Usable frame of the screen holding the anchor.
    ///   - horizontalOffset: Gap between the pointer and the icon's left edge.
    ///   - verticalGap: Gap between the selection (or the pointer's line) and the icon.
    ///   - edgeMargin: Minimum distance kept from the screen edges.
    public static func origin(
        anchor: CGPoint,
        selectionRect: CGRect? = nil,
        iconSize: CGSize,
        visibleFrame: CGRect,
        horizontalOffset: CGFloat = 8,
        verticalGap: CGFloat = 4,
        edgeMargin: CGFloat = 4
    ) -> CGPoint {
        let minX = visibleFrame.minX + edgeMargin
        let maxX = max(minX, visibleFrame.maxX - iconSize.width - edgeMargin)
        let minY = visibleFrame.minY + edgeMargin
        let maxY = max(minY, visibleFrame.maxY - iconSize.height - edgeMargin)

        // Prefer the right-hand side of the pointer; flip to the left when the screen edge is too close.
        var x = anchor.x + horizontalOffset
        if x > maxX {
            x = anchor.x - horizontalOffset - iconSize.width
        }

        // A drag that ended near the top of a multi-line selection puts the icon above it;
        // everything else goes below, so the icon never covers the selected text.
        let isMultiLine = (selectionRect?.height ?? 0) > multiLineHeightThreshold
        var placeAbove = false
        if isMultiLine, let selectionRect, anchor.y > selectionRect.midY {
            placeAbove = true
        }

        func belowY() -> CGFloat {
            let bottom = min(anchor.y - assumedHalfLineHeight, selectionRect?.minY ?? .greatestFiniteMagnitude)
            return bottom - verticalGap - iconSize.height
        }
        func aboveY() -> CGFloat {
            let top = max(anchor.y + assumedHalfLineHeight, selectionRect?.maxY ?? -.greatestFiniteMagnitude)
            return top + verticalGap
        }

        var y = placeAbove ? aboveY() : belowY()
        if y < minY, !placeAbove, aboveY() <= maxY {
            y = aboveY()
        } else if y > maxY, placeAbove, belowY() >= minY {
            y = belowY()
        }

        return CGPoint(
            x: round(min(max(x, minX), maxX)),
            y: round(min(max(y, minY), maxY))
        )
    }
}
