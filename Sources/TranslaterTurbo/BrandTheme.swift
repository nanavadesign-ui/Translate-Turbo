import AppKit
import SwiftUI

/// Official brand color tokens and vector graphics from `translator-turbo-brand/`.
enum BrandTheme {
    // Light-surface tokens ("Ультрафиолет + искра")
    static let violet = Color(red: 0x6C / 255.0, green: 0x3B / 255.0, blue: 0xFF / 255.0)
    static let pink = Color(red: 1.0, green: 0x3D / 255.0, blue: 0x8B / 255.0)
    static let spark = Color(red: 1.0, green: 0xC9 / 255.0, blue: 0x3C / 255.0)
    static let deepInk = Color(red: 0x1B / 255.0, green: 0x12 / 255.0, blue: 0x50 / 255.0)

    // Dark-surface bright tokens
    static let violetBright = Color(red: 0x8F / 255.0, green: 0x6B / 255.0, blue: 1.0)
    static let pinkBright = Color(red: 1.0, green: 0x5F / 255.0, blue: 0xA0 / 255.0)
    static let sparkBright = Color(red: 1.0, green: 0xD2 / 255.0, blue: 0x5E / 255.0)

    static func accent(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? violetBright : violet
    }

    static let borderGradient = LinearGradient(
        colors: [
            violetBright.opacity(0.42),
            pinkBright.opacity(0.28),
            sparkBright.opacity(0.18)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let primaryActionGradient = LinearGradient(
        colors: [violet, Color(red: 0.56, green: 0.28, blue: 1.0)],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let softSurfaceGradient = LinearGradient(
        colors: [
            violet.opacity(0.14),
            pink.opacity(0.08),
            spark.opacity(0.05)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Pure SwiftUI vector renderer for the official tilted 2-bubble + central-lens brand mark (`430×352`).
struct BrandMarkView: View {
    var size: CGFloat = 18
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let width = size * (430.0 / 352.0)
        Canvas { context, canvasSize in
            let scale = min(canvasSize.width / 430.0, canvasSize.height / 352.0)
            let dx = (canvasSize.width - 430.0 * scale) * 0.5
            let dy = (canvasSize.height - 352.0 * scale) * 0.5

            @inline(__always)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: dx + x * scale, y: dy + y * scale)
            }

            let isDark = (colorScheme == .dark)
            let colorA = isDark ? BrandTheme.violetBright : BrandTheme.violet
            let colorB = isDark ? BrandTheme.pinkBright : BrandTheme.pink
            let colorLens = isDark ? BrandTheme.sparkBright : BrandTheme.spark

            var bubbleA = Path()
            bubbleA.move(to: pt(123.8, 16))
            bubbleA.addLine(to: pt(259.8, 16))
            bubbleA.addCurve(to: pt(312.3, 80), control1: pt(295.1, 16), control2: pt(318.6, 44.7))
            bubbleA.addLine(to: pt(303.6, 128))
            bubbleA.addLine(to: pt(207.6, 128))
            bubbleA.addCurve(to: pt(132.1, 192), control1: pt(172.3, 128), control2: pt(138.5, 156.7))
            bubbleA.addLine(to: pt(126.4, 224))
            bubbleA.addLine(to: pt(115.4, 224))
            bubbleA.addLine(to: pt(41.7, 270.3))
            bubbleA.addCurve(to: pt(16.6, 256), control1: pt(24.5, 281.2), control2: pt(13.2, 274.7))
            bubbleA.addLine(to: pt(48.3, 80))
            bubbleA.addCurve(to: pt(123.8, 16), control1: pt(54.6, 44.7), control2: pt(88.4, 16))
            bubbleA.closeSubpath()

            var bubbleB = Path()
            bubbleB.move(to: pt(314.6, 128))
            bubbleB.addLine(to: pt(388.2, 81.7))
            bubbleB.addCurve(to: pt(413.4, 96), control1: pt(405.4, 70.8), control2: pt(416.8, 77.3))
            bubbleB.addLine(to: pt(381.7, 272))
            bubbleB.addCurve(to: pt(306.2, 336), control1: pt(375.4, 307.3), control2: pt(341.5, 336))
            bubbleB.addLine(to: pt(170.2, 336))
            bubbleB.addCurve(to: pt(117.7, 272), control1: pt(134.8, 336), control2: pt(111.4, 307.3))
            bubbleB.addLine(to: pt(126.4, 224))
            bubbleB.addLine(to: pt(222.4, 224))
            bubbleB.addCurve(to: pt(297.9, 160), control1: pt(257.7, 224), control2: pt(291.5, 195.3))
            bubbleB.addLine(to: pt(303.6, 128))
            bubbleB.addLine(to: pt(314.6, 128))
            bubbleB.closeSubpath()

            var lens = Path()
            lens.move(to: pt(207.6, 128))
            lens.addLine(to: pt(303.6, 128))
            lens.addLine(to: pt(297.9, 160))
            lens.addCurve(to: pt(222.4, 224), control1: pt(291.5, 195.3), control2: pt(257.7, 224))
            lens.addLine(to: pt(126.4, 224))
            lens.addLine(to: pt(132.1, 192))
            lens.addCurve(to: pt(207.6, 128), control1: pt(138.5, 156.7), control2: pt(172.3, 128))
            lens.closeSubpath()

            context.fill(bubbleA, with: .color(colorA))
            context.fill(bubbleB, with: .color(colorB))
            context.fill(lens, with: .color(colorLens))
        }
        .frame(width: width, height: size)
        .accessibilityHidden(true)
    }
}

struct AppIconBadgeView: View {
    var size: CGFloat = 68

    var body: some View {
        Image(nsImage: resolvedAppIcon())
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }

    private func resolvedAppIcon() -> NSImage {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icnsImage = NSImage(contentsOf: icnsURL) {
            if let bestRep = icnsImage.representations.max(by: { $0.pixelsWide < $1.pixelsWide }) {
                let singleRep = NSImage(size: NSSize(width: bestRep.pixelsWide, height: bestRep.pixelsHigh))
                singleRep.addRepresentation(bestRep)
                return singleRep
            }
            return icnsImage
        }
        let localIconURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("docs/assets/app-icon.png")
        if let fileImage = NSImage(contentsOf: localIconURL) {
            return fileImage
        }
        return NSApp?.applicationIconImage ?? NSImage(size: NSSize(width: size, height: size))
    }
}

struct BrandLockupView: View {
    var height: CGFloat = 22
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(nsImage: resolvedLockupImage())
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(height: height)
    }

    private func resolvedLockupImage() -> NSImage {
        let isDark = colorScheme == .dark
        let resourceName = isDark ? "BrandLockupDark" : "BrandLockupLight"
        if let url = Bundle.main.url(forResource: resourceName, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }

        let filename = isDark
            ? "turbo-06-horizontal-oneline_color-dark-bg_512px.png"
            : "turbo-06-horizontal-oneline_color-light-bg_512px.png"
        let localURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("translator-turbo-brand/translator-turbo-brand/png")
            .appendingPathComponent(filename)
        if let fileImage = NSImage(contentsOf: localURL) {
            return fileImage
        }

        return NSApp?.applicationIconImage ?? NSImage(size: NSSize(width: height, height: height))
    }
}
