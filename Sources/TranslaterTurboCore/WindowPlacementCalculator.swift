import CoreGraphics
import Foundation

/// Computes screen coordinates for the floating translator panel so it docks cleanly without blocking text.
public struct WindowPlacementCalculator: Sendable {
    public static func computeOrigin(
        placement: WindowPlacementMode,
        panelSize: CGSize,
        visibleFrame: CGRect,
        mouseLocation: CGPoint,
        edgeMargin: CGFloat = 20
    ) -> CGPoint {
        let minX = visibleFrame.minX + edgeMargin
        let maxX = max(minX, visibleFrame.maxX - panelSize.width - edgeMargin)
        let minY = visibleFrame.minY + edgeMargin
        let maxY = max(minY, visibleFrame.maxY - panelSize.height - edgeMargin)

        let rawOrigin: CGPoint
        switch placement {
        case .smartSide:
            let onRightEdge = mouseLocation.x <= visibleFrame.midX
            let x = onRightEdge ? maxX : minX
            let y = mouseLocation.y - panelSize.height * 0.45
            rawOrigin = CGPoint(x: x, y: y)

        case .topRight:
            rawOrigin = CGPoint(x: maxX, y: maxY)

        case .topLeft:
            rawOrigin = CGPoint(x: minX, y: maxY)

        case .center:
            let x = visibleFrame.midX - panelSize.width * 0.5
            let y = visibleFrame.maxY - visibleFrame.height * 0.19 - panelSize.height
            rawOrigin = CGPoint(x: x, y: y)
        }

        let clampedX = min(max(rawOrigin.x, minX), maxX)
        let clampedY = min(max(rawOrigin.y, minY), maxY)
        return CGPoint(x: round(clampedX), y: round(clampedY))
    }
}
