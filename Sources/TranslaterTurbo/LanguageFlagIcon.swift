import AppKit
import CoreGraphics
import SwiftUI
import TranslaterTurboCore

/// Renders bespoke, crisp vector rounded-rectangle flag icons for all supported languages.
@MainActor
enum LanguageFlagRenderer {
    private static var cache: [String: NSImage] = [:]

    static func image(for language: AppLanguage, width: CGFloat = 18, height: CGFloat = 13) -> NSImage {
        let key = "\(language.code)-\(Int(width * 10))x\(Int(height * 10))"
        if let cached = cache[key] {
            return cached
        }

        let scale: CGFloat = 3.0
        let pxW = max(1, Int(round(width * scale)))
        let pxH = max(1, Int(round(height * scale)))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pxW,
            pixelsHigh: pxH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ),
        let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            return NSImage(size: NSSize(width: width, height: height))
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Flip to top-left origin and work in logical point coordinates.
        ctx.translateBy(x: 0, y: CGFloat(pxH))
        ctx.scaleBy(x: scale, y: -scale)

        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        drawFlag(for: language, in: bounds, context: ctx)

        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: NSSize(width: width, height: height))
        result.addRepresentation(rep)
        cache[key] = result
        return result
    }

    static func menuImage(for language: AppLanguage) -> NSImage {
        image(for: language, width: 18, height: 13)
    }

    // MARK: - Drawing

    private static func drawFlag(for language: AppLanguage, in rect: CGRect, context ctx: CGContext) {
        let radius = rect.height * 0.25
        let clipPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        ctx.saveGState()
        ctx.addPath(clipPath)
        ctx.clip()

        switch language.code {
        case "zh-Hans":
            drawChina(in: rect, context: ctx)
        case "zh-Hant":
            drawTaiwan(in: rect, context: ctx)
        default:
            switch language.baseCode {
            case "en":
                drawUK(in: rect, context: ctx)
            case "de":
                drawHorizontalStripes([rgb(0.11, 0.12, 0.16), rgb(0.87, 0.14, 0.18), rgb(0.97, 0.77, 0.10)], in: rect, context: ctx)
            case "ru":
                drawHorizontalStripes([rgb(0.97, 0.98, 0.99), rgb(0.12, 0.34, 0.85), rgb(0.88, 0.16, 0.21)], in: rect, context: ctx)
            case "es":
                drawSpain(in: rect, context: ctx)
            case "fr":
                drawVerticalStripes([rgb(0.11, 0.31, 0.85), rgb(0.97, 0.98, 0.99), rgb(0.88, 0.18, 0.22)], in: rect, context: ctx)
            case "it":
                drawVerticalStripes([rgb(0.09, 0.61, 0.34), rgb(0.97, 0.98, 0.99), rgb(0.86, 0.17, 0.23)], in: rect, context: ctx)
            case "pt":
                drawPortugal(in: rect, context: ctx)
            case "pl":
                drawHorizontalStripes([rgb(0.97, 0.98, 0.99), rgb(0.86, 0.13, 0.24)], in: rect, context: ctx)
            case "uk":
                drawHorizontalStripes([rgb(0.12, 0.49, 0.92), rgb(0.97, 0.78, 0.11)], in: rect, context: ctx)
            case "nl":
                drawHorizontalStripes([rgb(0.83, 0.13, 0.20), rgb(0.97, 0.98, 0.99), rgb(0.13, 0.31, 0.65)], in: rect, context: ctx)
            case "tr":
                drawTurkey(in: rect, context: ctx)
            case "ja":
                drawJapan(in: rect, context: ctx)
            case "ko":
                drawKorea(in: rect, context: ctx)
            case "ar":
                drawArabic(in: rect, context: ctx)
            case "hi":
                drawIndia(in: rect, context: ctx)
            case "vi":
                drawVietnam(in: rect, context: ctx)
            case "id":
                drawHorizontalStripes([rgb(0.86, 0.13, 0.18), rgb(0.97, 0.98, 0.99)], in: rect, context: ctx)
            case "th":
                drawThailand(in: rect, context: ctx)
            default:
                drawBrandFallback(for: language, in: rect, context: ctx)
            }
        }

        // Subtle top gloss sheen for unified icon polish.
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [rgba(1, 1, 1, 0.22), rgba(1, 1, 1, 0.0)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.height * 0.55),
                options: []
            )
        }

        ctx.restoreGState()

        // Crisp 0.5pt neutral rim so light flags (e.g. RU/JP/PL/KR) read sharply on any surface.
        let rimRect = rect.insetBy(dx: 0.25, dy: 0.25)
        let rimPath = CGPath(roundedRect: rimRect, cornerWidth: max(0, radius - 0.25), cornerHeight: max(0, radius - 0.25), transform: nil)
        ctx.addPath(rimPath)
        ctx.setStrokeColor(rgba(0.55, 0.55, 0.62, 0.38))
        ctx.setLineWidth(0.5)
        ctx.strokePath()
    }

    // MARK: - Individual Vector Flags

    private static func drawHorizontalStripes(_ colors: [CGColor], in rect: CGRect, context ctx: CGContext) {
        let count = CGFloat(colors.count)
        let stripeH = rect.height / count
        for (idx, color) in colors.enumerated() {
            ctx.setFillColor(color)
            ctx.fill(CGRect(x: 0, y: CGFloat(idx) * stripeH - 0.2, width: rect.width, height: stripeH + 0.4))
        }
    }

    private static func drawVerticalStripes(_ colors: [CGColor], in rect: CGRect, context ctx: CGContext) {
        let count = CGFloat(colors.count)
        let stripeW = rect.width / count
        for (idx, color) in colors.enumerated() {
            ctx.setFillColor(color)
            ctx.fill(CGRect(x: CGFloat(idx) * stripeW - 0.2, y: 0, width: stripeW + 0.4, height: rect.height))
        }
    }

    private static func drawUK(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.09, 0.22, 0.59))
        ctx.fill(rect)

        // White diagonals
        ctx.setStrokeColor(rgb(0.98, 0.98, 1.0))
        ctx.setLineCap(.butt)
        ctx.setLineWidth(h * 0.22)
        ctx.move(to: CGPoint(x: 0, y: 0))
        ctx.addLine(to: CGPoint(x: w, y: h))
        ctx.move(to: CGPoint(x: w, y: 0))
        ctx.addLine(to: CGPoint(x: 0, y: h))
        ctx.strokePath()

        // Crimson diagonals
        ctx.setStrokeColor(rgb(0.88, 0.15, 0.23))
        ctx.setLineWidth(h * 0.10)
        ctx.move(to: CGPoint(x: 0, y: 0))
        ctx.addLine(to: CGPoint(x: w, y: h))
        ctx.move(to: CGPoint(x: w, y: 0))
        ctx.addLine(to: CGPoint(x: 0, y: h))
        ctx.strokePath()

        // White St. George cross backing
        ctx.setFillColor(rgb(0.98, 0.98, 1.0))
        let crossOuter = h * 0.32
        ctx.fill(CGRect(x: 0, y: (h - crossOuter) * 0.5, width: w, height: crossOuter))
        ctx.fill(CGRect(x: (w - crossOuter) * 0.5, y: 0, width: crossOuter, height: h))

        // Crimson St. George cross
        ctx.setFillColor(rgb(0.88, 0.15, 0.23))
        let crossInner = h * 0.19
        ctx.fill(CGRect(x: 0, y: (h - crossInner) * 0.5, width: w, height: crossInner))
        ctx.fill(CGRect(x: (w - crossInner) * 0.5, y: 0, width: crossInner, height: h))
    }

    private static func drawSpain(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.85, 0.13, 0.20))
        ctx.fill(rect)
        ctx.setFillColor(rgb(0.98, 0.78, 0.14))
        ctx.fill(CGRect(x: 0, y: h * 0.25, width: w, height: h * 0.50))

        // Stylized emblem mark on the hoist third
        let cx = w * 0.30
        let cy = h * 0.50
        ctx.setFillColor(rgb(0.80, 0.14, 0.18))
        ctx.fill(CGRect(x: cx - w * 0.055, y: cy - h * 0.12, width: w * 0.11, height: h * 0.22))
        ctx.setFillColor(rgb(0.95, 0.65, 0.12))
        ctx.fill(CGRect(x: cx - w * 0.04, y: cy - h * 0.16, width: w * 0.08, height: h * 0.045))
    }

    private static func drawPortugal(in rect: CGRect, context ctx: CGContext) {
        let split = rect.width * 0.39
        ctx.setFillColor(rgb(0.08, 0.50, 0.26))
        ctx.fill(CGRect(x: 0, y: 0, width: split + 0.3, height: rect.height))
        ctx.setFillColor(rgb(0.86, 0.16, 0.22))
        ctx.fill(CGRect(x: split, y: 0, width: rect.width - split, height: rect.height))

        let r = rect.height * 0.20
        ctx.setFillColor(rgb(0.96, 0.78, 0.17))
        ctx.fillEllipse(in: CGRect(x: split - r, y: rect.midY - r, width: r * 2, height: r * 2))
        let innerR = r * 0.58
        ctx.setFillColor(rgb(0.86, 0.16, 0.22))
        ctx.fillEllipse(in: CGRect(x: split - innerR, y: rect.midY - innerR, width: innerR * 2, height: innerR * 2))
    }

    private static func drawTurkey(in rect: CGRect, context ctx: CGContext) {
        ctx.setFillColor(rgb(0.87, 0.12, 0.20))
        ctx.fill(rect)

        let outerR = rect.height * 0.26
        let cx = rect.width * 0.38
        let cy = rect.midY
        ctx.setFillColor(rgb(1, 1, 1))
        ctx.fillEllipse(in: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))

        let innerR = rect.height * 0.21
        let ix = cx + rect.height * 0.075
        ctx.setFillColor(rgb(0.87, 0.12, 0.20))
        ctx.fillEllipse(in: CGRect(x: ix - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2))

        ctx.setFillColor(rgb(1, 1, 1))
        addStarPath(in: ctx, center: CGPoint(x: rect.width * 0.64, y: cy), outerRadius: rect.height * 0.13, innerRadius: rect.height * 0.055)
        ctx.fillPath()
    }

    private static func drawJapan(in rect: CGRect, context ctx: CGContext) {
        ctx.setFillColor(rgb(0.97, 0.98, 0.99))
        ctx.fill(rect)
        let r = rect.height * 0.29
        ctx.setFillColor(rgb(0.86, 0.13, 0.24))
        ctx.fillEllipse(in: CGRect(x: rect.midX - r, y: rect.midY - r, width: r * 2, height: r * 2))
    }

    private static func drawKorea(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.97, 0.98, 0.99))
        ctx.fill(rect)

        // Taegeuk circle
        let r = h * 0.26
        let center = CGPoint(x: rect.midX, y: rect.midY)
        ctx.saveGState()
        let disc = CGPath(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2), transform: nil)
        ctx.addPath(disc)
        ctx.clip()
        ctx.setFillColor(rgb(0.86, 0.16, 0.23))
        ctx.fill(CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r))
        ctx.setFillColor(rgb(0.12, 0.33, 0.75))
        ctx.fill(CGRect(x: center.x - r, y: center.y, width: r * 2, height: r))
        ctx.setFillColor(rgb(0.86, 0.16, 0.23))
        ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r * 0.5, width: r, height: r))
        ctx.setFillColor(rgb(0.12, 0.33, 0.75))
        ctx.fillEllipse(in: CGRect(x: center.x, y: center.y - r * 0.5, width: r, height: r))
        ctx.restoreGState()

        // Four subtle corner trigrams
        ctx.setStrokeColor(rgb(0.12, 0.13, 0.18))
        ctx.setLineWidth(h * 0.065)
        let offsets: [(CGFloat, CGFloat, CGFloat)] = [
            (w * 0.21, h * 0.25, -0.58),
            (w * 0.79, h * 0.25, 0.58),
            (w * 0.21, h * 0.75, 0.58),
            (w * 0.79, h * 0.75, -0.58)
        ]
        for (ox, oy, angle) in offsets {
            ctx.saveGState()
            ctx.translateBy(x: ox, y: oy)
            ctx.rotate(by: angle)
            ctx.move(to: CGPoint(x: -w * 0.075, y: -h * 0.045))
            ctx.addLine(to: CGPoint(x: w * 0.075, y: -h * 0.045))
            ctx.move(to: CGPoint(x: -w * 0.075, y: h * 0.045))
            ctx.addLine(to: CGPoint(x: w * 0.075, y: h * 0.045))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static func drawChina(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.87, 0.14, 0.18))
        ctx.fill(rect)
        ctx.setFillColor(rgb(0.98, 0.82, 0.17))

        addStarPath(in: ctx, center: CGPoint(x: w * 0.25, y: h * 0.33), outerRadius: h * 0.17, innerRadius: h * 0.07)
        ctx.fillPath()

        let miniCenters = [
            CGPoint(x: w * 0.43, y: h * 0.17),
            CGPoint(x: w * 0.50, y: h * 0.29),
            CGPoint(x: w * 0.49, y: h * 0.44),
            CGPoint(x: w * 0.41, y: h * 0.55)
        ]
        for pt in miniCenters {
            let dotR = h * 0.048
            ctx.fillEllipse(in: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2))
        }
    }

    private static func drawTaiwan(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.87, 0.14, 0.20))
        ctx.fill(rect)

        let canton = CGRect(x: 0, y: 0, width: w * 0.50, height: h * 0.54)
        ctx.setFillColor(rgb(0.11, 0.23, 0.55))
        ctx.fill(canton)

        ctx.setFillColor(rgb(1, 1, 1))
        addStarPath(in: ctx, center: CGPoint(x: canton.midX, y: canton.midY), outerRadius: h * 0.18, innerRadius: h * 0.095, points: 10)
        ctx.fillPath()
    }

    private static func drawArabic(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        ctx.setFillColor(rgb(0.08, 0.50, 0.29))
        ctx.fill(rect)

        ctx.setFillColor(rgb(1, 1, 1))
        ctx.fill(CGRect(x: w * 0.24, y: h * 0.34, width: w * 0.52, height: h * 0.10))
        ctx.fill(CGRect(x: w * 0.30, y: h * 0.52, width: w * 0.40, height: h * 0.07))
        ctx.fill(CGRect(x: w * 0.24, y: h * 0.67, width: w * 0.46, height: h * 0.07))
    }

    private static func drawIndia(in rect: CGRect, context ctx: CGContext) {
        drawHorizontalStripes([rgb(0.96, 0.56, 0.11), rgb(0.97, 0.98, 0.99), rgb(0.09, 0.54, 0.28)], in: rect, context: ctx)
        let r = rect.height * 0.12
        ctx.setStrokeColor(rgb(0.11, 0.29, 0.62))
        ctx.setLineWidth(rect.height * 0.045)
        ctx.strokeEllipse(in: CGRect(x: rect.midX - r, y: rect.midY - r, width: r * 2, height: r * 2))
    }

    private static func drawVietnam(in rect: CGRect, context ctx: CGContext) {
        ctx.setFillColor(rgb(0.85, 0.15, 0.18))
        ctx.fill(rect)
        ctx.setFillColor(rgb(0.98, 0.82, 0.18))
        addStarPath(in: ctx, center: CGPoint(x: rect.midX, y: rect.midY), outerRadius: rect.height * 0.28, innerRadius: rect.height * 0.115)
        ctx.fillPath()
    }

    private static func drawThailand(in rect: CGRect, context ctx: CGContext) {
        let w = rect.width
        let h = rect.height
        let bands: [(CGFloat, CGFloat, CGColor)] = [
            (0.0, 1.0 / 6.0, rgb(0.85, 0.13, 0.20)),
            (1.0 / 6.0, 2.0 / 6.0, rgb(0.97, 0.98, 0.99)),
            (2.0 / 6.0, 4.0 / 6.0, rgb(0.14, 0.23, 0.49)),
            (4.0 / 6.0, 5.0 / 6.0, rgb(0.97, 0.98, 0.99)),
            (5.0 / 6.0, 1.0, rgb(0.85, 0.13, 0.20))
        ]
        for (start, end, color) in bands {
            ctx.setFillColor(color)
            ctx.fill(CGRect(x: 0, y: start * h - 0.2, width: w, height: (end - start) * h + 0.4))
        }
    }

    private static func drawBrandFallback(for language: AppLanguage, in rect: CGRect, context ctx: CGContext) {
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [rgb(0.42, 0.23, 1.0), rgb(1.0, 0.24, 0.55)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: rect.width, y: rect.height),
                options: []
            )
        }

        let fontSize = max(6.5, rect.height * 0.52)
        let attr = NSAttributedString(
            string: String(language.shortBadge.prefix(2)),
            attributes: [
                .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: NSColor.white
            ]
        )
        let size = attr.size()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        attr.draw(at: CGPoint(x: rect.midX - size.width * 0.5, y: rect.midY - size.height * 0.52))
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - Helpers

    private static func addStarPath(
        in ctx: CGContext,
        center: CGPoint,
        outerRadius: CGFloat,
        innerRadius: CGFloat,
        points: Int = 5
    ) {
        let totalVertices = points * 2
        let angleStep = CGFloat.pi / CGFloat(points)
        var angle = -CGFloat.pi / 2

        for i in 0..<totalVertices {
            let r = (i % 2 == 0) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 {
                ctx.move(to: pt)
            } else {
                ctx.addLine(to: pt)
            }
            angle += angleStep
        }
        ctx.closePath()
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
        CGColor(red: r, green: g, blue: b, alpha: 1.0)
    }

    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) -> CGColor {
        CGColor(red: r, green: g, blue: b, alpha: a)
    }
}

/// Crisp bespoke vector flag icon for any `AppLanguage`.
struct LanguageFlagIcon: View {
    let language: AppLanguage
    var width: CGFloat = 18
    var height: CGFloat = 13

    var body: some View {
        Image(nsImage: LanguageFlagRenderer.image(for: language, width: width, height: height))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}
