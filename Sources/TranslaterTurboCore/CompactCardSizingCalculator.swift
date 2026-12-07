import CoreGraphics
import Foundation

/// Computes text-adaptive dimensions for the floating compact translation card.
public struct CompactCardSizingCalculator: Sendable {
    public static let headerHeight: CGFloat = 30
    public static let bannerHeight: CGFloat = 28
    public static let horizontalPadding: CGFloat = 32 // 16pt leading + 16pt trailing
    public static let verticalBodyPadding: CGFloat = 20 // 4pt top + 16pt bottom
    public static let singleMinWidth: CGFloat = 236
    public static let singleMinHeight: CGFloat = 92
    public static let dualMinWidth: CGFloat = 280
    public static let dualMinHeight: CGFloat = 132

    public static func preferredWidth(
        singleLineWidth: CGFloat,
        textLength: Int,
        containsNewline: Bool,
        isDualMode: Bool,
        visibleFrame: CGRect
    ) -> CGFloat {
        let screenCap = max(320, visibleFrame.width * 0.46)
        if isDualMode {
            let adaptiveMax = min(540, screenCap)
            return round(min(adaptiveMax, max(dualMinWidth, ceil(singleLineWidth) + horizontalPadding + 8)))
        }

        let adaptiveMax: CGFloat
        if textLength <= 90 && !containsNewline {
            adaptiveMax = min(430, screenCap)
        } else if textLength <= 240 {
            adaptiveMax = min(500, screenCap)
        } else {
            adaptiveMax = min(560, screenCap)
        }
        return round(min(adaptiveMax, max(singleMinWidth, ceil(singleLineWidth) + horizontalPadding + 8)))
    }

    public static func maxHeight(isDualMode: Bool, visibleFrame: CGRect) -> CGFloat {
        if isDualMode {
            return round(min(580, max(300, visibleFrame.height * 0.68)))
        }
        return round(min(560, max(280, visibleFrame.height * 0.65)))
    }

    public static func computeHeight(
        bodyContentHeight: CGFloat,
        isDualMode: Bool,
        hasBanner: Bool,
        visibleFrame: CGRect
    ) -> CGFloat {
        let minH = isDualMode ? dualMinHeight : singleMinHeight
        let maxH = maxHeight(isDualMode: isDualMode, visibleFrame: visibleFrame)
        let total = headerHeight + (hasBanner ? bannerHeight : 0) + ceil(bodyContentHeight) + 6
        return round(min(maxH, max(minH, total)))
    }
}
