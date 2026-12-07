import CoreGraphics
import Foundation

/// Computes screen coordinates for the floating translator panel so it docks cleanly without blocking text.
public struct WindowPlacementCalculator: Sendable {
    public enum VerticalAnchor: Sendable, Equatable {
        /// Top edge stays anchored below selection (growing taller expands downward).
        case topFixed
        /// Bottom edge stays anchored above selection (growing taller expands upward).
        case bottomFixed
    }

    public struct PlacementResult: Sendable, Equatable {
        public let origin: CGPoint
        public let verticalAnchor: VerticalAnchor

        public init(origin: CGPoint, verticalAnchor: VerticalAnchor) {
            self.origin = origin
            self.verticalAnchor = verticalAnchor
        }
    }

    public static func computeOrigin(
        placement: WindowPlacementMode,
        panelSize: CGSize,
        visibleFrame: CGRect,
        mouseLocation: CGPoint,
        selectionRect: CGRect? = nil,
        edgeMargin: CGFloat = 20
    ) -> CGPoint {
        computePlacement(
            placement: placement,
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            mouseLocation: mouseLocation,
            selectionRect: selectionRect,
            edgeMargin: edgeMargin
        ).origin
    }

    public static func computePlacement(
        placement: WindowPlacementMode,
        panelSize: CGSize,
        visibleFrame: CGRect,
        mouseLocation: CGPoint,
        selectionRect: CGRect? = nil,
        edgeMargin: CGFloat = 20,
        selectionGap: CGFloat = 10
    ) -> PlacementResult {
        let minX = visibleFrame.minX + edgeMargin
        let maxX = max(minX, visibleFrame.maxX - panelSize.width - edgeMargin)
        let minY = visibleFrame.minY + edgeMargin
        let maxY = max(minY, visibleFrame.maxY - panelSize.height - edgeMargin)

        let rawOrigin: CGPoint
        var anchor: VerticalAnchor = .topFixed

        switch placement {
        case .nearSelection:
            let anchorRect = resolvedAnchorRect(
                selectionRect: selectionRect,
                mouseLocation: mouseLocation,
                visibleFrame: visibleFrame
            )

            // For tall multi-line selections, place cleanly beside the text if horizontal space permits.
            if anchorRect.height > 150 {
                let spaceRight = (visibleFrame.maxX - edgeMargin) - (anchorRect.maxX + selectionGap)
                let spaceLeft = (anchorRect.minX - selectionGap) - (visibleFrame.minX + edgeMargin)
                if spaceRight >= panelSize.width {
                    rawOrigin = CGPoint(
                        x: anchorRect.maxX + selectionGap,
                        y: anchorRect.maxY - panelSize.height
                    )
                    anchor = .topFixed
                    break
                } else if spaceLeft >= panelSize.width {
                    rawOrigin = CGPoint(
                        x: anchorRect.minX - selectionGap - panelSize.width,
                        y: anchorRect.maxY - panelSize.height
                    )
                    anchor = .topFixed
                    break
                }
            }

            let preferredX = anchorRect.minX
            let spaceBelow = (anchorRect.minY - selectionGap) - minY
            let spaceAbove = (visibleFrame.maxY - edgeMargin) - (anchorRect.maxY + selectionGap)

            if spaceBelow >= panelSize.height {
                rawOrigin = CGPoint(
                    x: preferredX,
                    y: anchorRect.minY - selectionGap - panelSize.height
                )
                anchor = .topFixed
            } else if spaceAbove >= panelSize.height || spaceAbove > spaceBelow {
                rawOrigin = CGPoint(
                    x: preferredX,
                    y: anchorRect.maxY + selectionGap
                )
                anchor = .bottomFixed
            } else {
                rawOrigin = CGPoint(
                    x: preferredX,
                    y: anchorRect.minY - selectionGap - panelSize.height
                )
                anchor = .topFixed
            }

        case .smartSide:
            let onRightEdge = mouseLocation.x <= visibleFrame.midX
            let x = onRightEdge ? maxX : minX
            let y = mouseLocation.y - panelSize.height * 0.45
            rawOrigin = CGPoint(x: x, y: y)
            anchor = .topFixed

        case .topRight:
            rawOrigin = CGPoint(x: maxX, y: maxY)
            anchor = .topFixed

        case .center:
            let x = visibleFrame.midX - panelSize.width * 0.5
            let y = visibleFrame.maxY - visibleFrame.height * 0.19 - panelSize.height
            rawOrigin = CGPoint(x: x, y: y)
            anchor = .topFixed
        }

        let clampedX = min(max(rawOrigin.x, minX), maxX)
        let clampedY = min(max(rawOrigin.y, minY), maxY)
        return PlacementResult(
            origin: CGPoint(x: round(clampedX), y: round(clampedY)),
            verticalAnchor: anchor
        )
    }

    private static func resolvedAnchorRect(
        selectionRect: CGRect?,
        mouseLocation: CGPoint,
        visibleFrame: CGRect
    ) -> CGRect {
        if let selectionRect,
           !selectionRect.isNull,
           !selectionRect.isInfinite,
           selectionRect.width >= 0,
           selectionRect.height >= 0,
           (selectionRect.width > 0 || selectionRect.height > 0),
           selectionRect.intersects(visibleFrame.insetBy(dx: -40, dy: -40)) {
            return selectionRect
        }
        return CGRect(
            x: mouseLocation.x - 4,
            y: mouseLocation.y - 10,
            width: 8,
            height: 20
        )
    }
}
