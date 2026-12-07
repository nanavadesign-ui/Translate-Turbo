#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation

struct CalloutSpec {
    let number: Int
    let title: String
    let summary: String
    /// Normalized coordinates (0...1, origin at TOP-LEFT of the image)
    let beforeRect: CGRect
    let afterRect: CGRect
}

struct RowSpec {
    let label: String
    let filename: String
    let callouts: [CalloutSpec]
}

let rows: [RowSpec] = [
    RowSpec(
        label: "1. Quick Card (⌘C × 2)",
        filename: "quick-card.png",
        callouts: [
            CalloutSpec(
                number: 1,
                title: "Rainbow gradient border & neon glow → 1 px neutral hairline",
                summary: "Removed borderGradient + multi-orb purple/pink glow; flat surface with crisp neutral stroke",
                beforeRect: CGRect(x: 0.140, y: 0.518, width: 0.520, height: 0.235),
                afterRect: CGRect(x: 0.140, y: 0.518, width: 0.520, height: 0.235)
            ),
            CalloutSpec(
                number: 2,
                title: "Heavy purple highlight & verbose hint → slate selection + tabular hint",
                summary: "Replaced saturated purple highlight & 'pressed here' copy with muted selection + monospace ⌘C × 2",
                beforeRect: CGRect(x: 0.128, y: 0.362, width: 0.672, height: 0.114),
                afterRect: CGRect(x: 0.128, y: 0.362, width: 0.672, height: 0.114)
            ),
        ]
    ),
    RowSpec(
        label: "2. Full Translator Window — Dual Mode",
        filename: "dual-mode.png",
        callouts: [
            CalloutSpec(
                number: 3,
                title: "Disconnected target pills → unified segmented control",
                summary: "Merged 4 separate pill buttons into one bordered segmented control with 1 px internal dividers",
                beforeRect: CGRect(x: 0.285, y: 0.104, width: 0.268, height: 0.074),
                afterRect: CGRect(x: 0.285, y: 0.104, width: 0.268, height: 0.074)
            ),
            CalloutSpec(
                number: 4,
                title: "Floating latency pill removed from header → moved to footer strip",
                summary: "Eliminated standalone '⚡ 24 ms' badge from toolbar; relocated to compact telemetry bar",
                beforeRect: CGRect(x: 0.688, y: 0.108, width: 0.090, height: 0.068),
                afterRect: CGRect(x: 0.688, y: 0.108, width: 0.090, height: 0.068)
            ),
            CalloutSpec(
                number: 5,
                title: "Nested box-inside-box cards → single hairline split",
                summary: "Removed inner rounded card wrappers around Deutsch / English; flush 16 px alignment + outlined Copy",
                beforeRect: CGRect(x: 0.502, y: 0.194, width: 0.430, height: 0.620),
                afterRect: CGRect(x: 0.502, y: 0.194, width: 0.430, height: 0.620)
            ),
            CalloutSpec(
                number: 6,
                title: "Chunky keycap chips & loose char count → tabular status bar",
                summary: "Unified '76 chars · Offline · 24 ms' in monospaced digits alongside flat inline shortcut hints",
                beforeRect: CGRect(x: 0.062, y: 0.770, width: 0.876, height: 0.132),
                afterRect: CGRect(x: 0.062, y: 0.822, width: 0.876, height: 0.080)
            ),
        ]
    ),
    RowSpec(
        label: "3. Onboarding — Language Setup",
        filename: "onboarding.png",
        callouts: [
            CalloutSpec(
                number: 7,
                title: "Purple stepper pills + chevrons → clean underline step tabs",
                summary: "Removed chunky active step pill and '>' clutter; sharp active underline indicator",
                beforeRect: CGRect(x: 0.108, y: 0.075, width: 0.784, height: 0.072),
                afterRect: CGRect(x: 0.108, y: 0.175, width: 0.784, height: 0.068)
            ),
            CalloutSpec(
                number: 8,
                title: "Duplicate app icon + wordmark stack → single brand lockup",
                summary: "Removed redundant white tile above identical mark; tightened hero copy to 1 factual sentence",
                beforeRect: CGRect(x: 0.215, y: 0.165, width: 0.570, height: 0.222),
                afterRect: CGRect(x: 0.112, y: 0.255, width: 0.560, height: 0.124)
            ),
            CalloutSpec(
                number: 9,
                title: "Purple gradient promo banner → flat hairline Routing row",
                summary: "Replaced purple gradient fill and glow border with neutral hairline rule row",
                beforeRect: CGRect(x: 0.118, y: 0.658, width: 0.764, height: 0.098),
                afterRect: CGRect(x: 0.118, y: 0.616, width: 0.764, height: 0.080)
            ),
        ]
    ),
    RowSpec(
        label: "4. Onboarding — Placement & Shortcuts",
        filename: "placement.png",
        callouts: [
            CalloutSpec(
                number: 10,
                title: "Dual pink/purple accents in previews → neutral slate + single accent",
                summary: "Toned down unselected wireframe cards to neutral gray; single violet accent only for selected card",
                beforeRect: CGRect(x: 0.114, y: 0.260, width: 0.772, height: 0.292),
                afterRect: CGRect(x: 0.114, y: 0.274, width: 0.772, height: 0.278)
            ),
            CalloutSpec(
                number: 11,
                title: "6 separate shortcut boxes → 1 hairline 2-column reference table",
                summary: "Collapsed 6 individual cards into structured tabular pairs; concise 'Finish' CTA button",
                beforeRect: CGRect(x: 0.114, y: 0.565, width: 0.772, height: 0.224),
                afterRect: CGRect(x: 0.114, y: 0.565, width: 0.772, height: 0.186)
            ),
        ]
    ),
    RowSpec(
        label: "5. Settings & Offline Language Packs",
        filename: "settings.png",
        callouts: [
            CalloutSpec(
                number: 12,
                title: "Purple tab pill + noisy icons → flat macOS underline tabs",
                summary: "Replaced pill highlight with crisp bottom underline; switched ALL CAPS headings to sentence case",
                beforeRect: CGRect(x: 0.240, y: 0.110, width: 0.520, height: 0.062),
                afterRect: CGRect(x: 0.310, y: 0.164, width: 0.380, height: 0.062)
            ),
            CalloutSpec(
                number: 13,
                title: "6 floating pack cards → 1 structured hairline-ruled table",
                summary: "Merged 6 bordered boxes into one calm 2-column table with quiet 'Ready' state labels",
                beforeRect: CGRect(x: 0.110, y: 0.520, width: 0.780, height: 0.240),
                afterRect: CGRect(x: 0.110, y: 0.548, width: 0.780, height: 0.210)
            ),
        ]
    ),
]

func loadNSImage(at path: String) -> NSImage {
    guard let img = NSImage(contentsOfFile: path) else {
        fatalError("Failed to load image at: \(path)")
    }
    return img
}

func pixelSize(of image: NSImage) -> CGSize {
    if let rep = image.representations.first {
        return CGSize(width: CGFloat(rep.pixelsWide), height: CGFloat(rep.pixelsHigh))
    }
    return image.size
}

/// Converts a top-left-origin rect to bottom-left AppKit/CoreGraphics coordinates.
func toCGRect(_ topOriginRect: CGRect, canvasHeight: CGFloat) -> CGRect {
    CGRect(
        x: topOriginRect.origin.x,
        y: canvasHeight - topOriginRect.origin.y - topOriginRect.height,
        width: topOriginRect.width,
        height: topOriginRect.height
    )
}

func drawRoundedRect(
    in ctx: CGContext,
    topRect: CGRect,
    canvasHeight: CGFloat,
    radius: CGFloat,
    fill: CGColor?,
    stroke: CGColor?,
    lineWidth: CGFloat = 1
) {
    let rect = toCGRect(topRect, canvasHeight: canvasHeight)
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    if let fill = fill {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
    }
    if let stroke = stroke {
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

func drawTextTop(
    _ string: String,
    atTop topPoint: CGPoint,
    canvasHeight: CGFloat,
    font: NSFont,
    color: NSColor,
    maxWidth: CGFloat? = nil
) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
    ]
    let attrStr = NSAttributedString(string: string, attributes: attrs)
    let measuredWidth = maxWidth ?? 2000
    let bounds = attrStr.boundingRect(
        with: CGSize(width: measuredWidth, height: 200),
        options: [.usesLineFragmentOrigin]
    )
    let drawOrigin = CGPoint(
        x: topPoint.x,
        y: canvasHeight - topPoint.y - ceil(bounds.height)
    )
    if let maxWidth = maxWidth {
        let rect = CGRect(x: drawOrigin.x, y: drawOrigin.y, width: maxWidth, height: ceil(bounds.height) + 2)
        attrStr.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    } else {
        attrStr.draw(at: drawOrigin)
    }
}

func drawCenteredTextTop(
    _ string: String,
    inTopRect topRect: CGRect,
    canvasHeight: CGFloat,
    font: NSFont,
    color: NSColor
) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
    ]
    let attrStr = NSAttributedString(string: string, attributes: attrs)
    let size = attrStr.size()
    let cgRect = toCGRect(topRect, canvasHeight: canvasHeight)
    let origin = CGPoint(
        x: cgRect.minX + (cgRect.width - size.width) / 2,
        y: cgRect.minY + (cgRect.height - size.height) / 2 + 0.5
    )
    attrStr.draw(at: origin)
}

func drawCalloutOverlay(
    in ctx: CGContext,
    imageTopOrigin: CGPoint,
    imageSize: CGSize,
    normRect: CGRect,
    number: Int,
    canvasHeight: CGFloat
) {
    let absTopRect = CGRect(
        x: imageTopOrigin.x + normRect.origin.x * imageSize.width,
        y: imageTopOrigin.y + normRect.origin.y * imageSize.height,
        width: normRect.size.width * imageSize.width,
        height: normRect.size.height * imageSize.height
    )

    let redStroke = NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 1.0).cgColor
    let redGlowFill = NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 0.06).cgColor

    drawRoundedRect(
        in: ctx,
        topRect: absTopRect,
        canvasHeight: canvasHeight,
        radius: 6,
        fill: redGlowFill,
        stroke: redStroke,
        lineWidth: 3.0
    )

    let badgeSize: CGFloat = 26
    let badgeTopRect = CGRect(
        x: max(imageTopOrigin.x + 4, absTopRect.minX - badgeSize * 0.42),
        y: max(imageTopOrigin.y + 4, absTopRect.minY - badgeSize * 0.42),
        width: badgeSize,
        height: badgeSize
    )
    let cgBadgeRect = toCGRect(badgeTopRect, canvasHeight: canvasHeight)

    ctx.saveGState()
    ctx.setFillColor(redStroke)
    ctx.fillEllipse(in: cgBadgeRect)
    ctx.setStrokeColor(NSColor(white: 0.08, alpha: 0.92).cgColor)
    ctx.setLineWidth(1.5)
    ctx.strokeEllipse(in: cgBadgeRect)
    ctx.restoreGState()

    drawCenteredTextTop(
        "\(number)",
        inTopRect: badgeTopRect,
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 13, weight: .bold),
        color: .white
    )
}

let cwd = FileManager.default.currentDirectoryPath
let beforeDir = cwd + "/backups/v1.5.0-before-unslop"
let afterDir = cwd + "/docs/screenshots"
let outputRepoPath = cwd + "/docs/comparisons/before-after-unslop.png"
let outputArtifactPath = "/Users/bambook/.gemini/antigravity/brain/3cf62e38-6106-49f2-a150-5a8f895031a1/before-after-unslop.png"

struct LoadedRow {
    let spec: RowSpec
    let beforeImg: NSImage
    let afterImg: NSImage
    let scaledSize: CGSize
}

let outerPad: CGFloat = 56
let colWidth: CGFloat = 940
let colGap: CGFloat = 88
let canvasWidth: CGFloat = outerPad * 2 + colWidth * 2 + colGap  // 2080
let rowLabelHeight: CGFloat = 34
let rowSpacing: CGFloat = 28
let headerHeight: CGFloat = 132
let colHeaderHeight: CGFloat = 46

let allCallouts = rows.flatMap(\.callouts)
let legendCols = 2
let legendRowsCount = Int(ceil(Double(allCallouts.count) / Double(legendCols)))
let legendRowHeight: CGFloat = 48
let legendPadding: CGFloat = 24
let legendHeight: CGFloat = legendPadding * 2 + 34 + CGFloat(legendRowsCount) * legendRowHeight

var loadedRows: [LoadedRow] = []
var rowsTotalHeight: CGFloat = 0

for row in rows {
    let bImg = loadNSImage(at: beforeDir + "/" + row.filename)
    let aImg = loadNSImage(at: afterDir + "/" + row.filename)
    let px = pixelSize(of: bImg)
    let scaledH = round(colWidth * (px.height / px.width))
    loadedRows.append(
        LoadedRow(
            spec: row,
            beforeImg: bImg,
            afterImg: aImg,
            scaledSize: CGSize(width: colWidth, height: scaledH)
        )
    )
    rowsTotalHeight += rowLabelHeight + scaledH + rowSpacing
}

let canvasHeight: CGFloat = headerHeight + colHeaderHeight + rowsTotalHeight + 16 + legendHeight + outerPad

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvasWidth),
    pixelsHigh: Int(canvasHeight),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Failed to create bitmap")
}

guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
    fatalError("Failed to create NSGraphicsContext")
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext

// Background
ctx.setFillColor(NSColor(red: 0.055, green: 0.057, blue: 0.068, alpha: 1.0).cgColor)
ctx.fill(CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))

// Header
drawTextTop(
    "Translate Turbo v1.6.0 — Unslop Redesign (Before vs After)",
    atTop: CGPoint(x: outerPad, y: 38),
    canvasHeight: canvasHeight,
    font: NSFont.systemFont(ofSize: 34, weight: .bold),
    color: .white
)
drawTextTop(
    "7-Pass Audit: Declutter · Copy · Typography · Icons & Brand · Colour · Controls · Hairline Layout",
    atTop: CGPoint(x: outerPad, y: 86),
    canvasHeight: canvasHeight,
    font: NSFont.systemFont(ofSize: 18, weight: .regular),
    color: NSColor(white: 0.68, alpha: 1.0)
)

// Divider under header
ctx.setFillColor(NSColor(white: 1.0, alpha: 0.10).cgColor)
ctx.fill(toCGRect(CGRect(x: outerPad, y: headerHeight - 8, width: canvasWidth - outerPad * 2, height: 1), canvasHeight: canvasHeight))

// Column Headers
let colHeaderY = headerHeight + 4
let beforeColX = outerPad
let afterColX = outerPad + colWidth + colGap

let beforePillTop = CGRect(x: beforeColX, y: colHeaderY, width: 176, height: 30)
drawRoundedRect(
    in: ctx,
    topRect: beforePillTop,
    canvasHeight: canvasHeight,
    radius: 6,
    fill: NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 0.16).cgColor,
    stroke: NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 0.55).cgColor,
    lineWidth: 1
)
drawCenteredTextTop(
    "BEFORE · v1.5.0",
    inTopRect: beforePillTop,
    canvasHeight: canvasHeight,
    font: NSFont.monospacedSystemFont(ofSize: 13.5, weight: .bold),
    color: NSColor(red: 1.0, green: 0.45, blue: 0.42, alpha: 1.0)
)

let afterPillTop = CGRect(x: afterColX, y: colHeaderY, width: 170, height: 30)
drawRoundedRect(
    in: ctx,
    topRect: afterPillTop,
    canvasHeight: canvasHeight,
    radius: 6,
    fill: NSColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 0.16).cgColor,
    stroke: NSColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 0.55).cgColor,
    lineWidth: 1
)
drawCenteredTextTop(
    "AFTER · v1.6.0",
    inTopRect: afterPillTop,
    canvasHeight: canvasHeight,
    font: NSFont.monospacedSystemFont(ofSize: 13.5, weight: .bold),
    color: NSColor(red: 0.42, green: 0.90, blue: 0.55, alpha: 1.0)
)

var cursorTopY = headerHeight + colHeaderHeight

for loaded in loadedRows {
    drawTextTop(
        loaded.spec.label,
        atTop: CGPoint(x: outerPad, y: cursorTopY + 4),
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 18, weight: .semibold),
        color: NSColor(white: 0.88, alpha: 1.0)
    )
    cursorTopY += rowLabelHeight

    let bTopRect = CGRect(x: beforeColX, y: cursorTopY, width: loaded.scaledSize.width, height: loaded.scaledSize.height)
    let aTopRect = CGRect(x: afterColX, y: cursorTopY, width: loaded.scaledSize.width, height: loaded.scaledSize.height)

    // Draw screenshots upright inside rounded clipping rects
    for (img, topRect) in [(loaded.beforeImg, bTopRect), (loaded.afterImg, aTopRect)] {
        let cgRect = toCGRect(topRect, canvasHeight: canvasHeight)
        ctx.saveGState()
        let clipPath = CGPath(roundedRect: cgRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.addPath(clipPath)
        ctx.clip()
        img.draw(in: cgRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: false, hints: nil)
        ctx.restoreGState()

        drawRoundedRect(
            in: ctx,
            topRect: topRect,
            canvasHeight: canvasHeight,
            radius: 10,
            fill: nil,
            stroke: NSColor(white: 1.0, alpha: 0.14).cgColor,
            lineWidth: 1
        )
    }

    // Center Arrow
    let arrowTopRect = CGRect(
        x: outerPad + colWidth,
        y: cursorTopY + loaded.scaledSize.height / 2 - 22,
        width: colGap,
        height: 44
    )
    drawCenteredTextTop(
        "→",
        inTopRect: arrowTopRect,
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 34, weight: .semibold),
        color: NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 0.90)
    )

    // Red Callout Outlines on both Before and After
    for callout in loaded.spec.callouts {
        drawCalloutOverlay(
            in: ctx,
            imageTopOrigin: bTopRect.origin,
            imageSize: loaded.scaledSize,
            normRect: callout.beforeRect,
            number: callout.number,
            canvasHeight: canvasHeight
        )
        drawCalloutOverlay(
            in: ctx,
            imageTopOrigin: aTopRect.origin,
            imageSize: loaded.scaledSize,
            normRect: callout.afterRect,
            number: callout.number,
            canvasHeight: canvasHeight
        )
    }

    cursorTopY += loaded.scaledSize.height + rowSpacing
}

// Legend Card
let legendTopRect = CGRect(
    x: outerPad,
    y: cursorTopY + 8,
    width: canvasWidth - outerPad * 2,
    height: legendHeight
)
drawRoundedRect(
    in: ctx,
    topRect: legendTopRect,
    canvasHeight: canvasHeight,
    radius: 12,
    fill: NSColor(red: 0.09, green: 0.095, blue: 0.11, alpha: 1.0).cgColor,
    stroke: NSColor(white: 1.0, alpha: 0.12).cgColor,
    lineWidth: 1
)

drawTextTop(
    "Callout Legend — What Changed (1–13)",
    atTop: CGPoint(x: legendTopRect.minX + legendPadding, y: legendTopRect.minY + 18),
    canvasHeight: canvasHeight,
    font: NSFont.systemFont(ofSize: 17, weight: .semibold),
    color: .white
)

let colInnerW = (legendTopRect.width - legendPadding * 3) / 2
for (idx, item) in allCallouts.enumerated() {
    let col = idx / legendRowsCount
    let rowIdx = idx % legendRowsCount
    let itemX = legendTopRect.minX + legendPadding + CGFloat(col) * (colInnerW + legendPadding)
    let itemTopY = legendTopRect.minY + 58 + CGFloat(rowIdx) * legendRowHeight

    let badgeTopRect = CGRect(x: itemX, y: itemTopY + 4, width: 24, height: 24)
    let cgBadge = toCGRect(badgeTopRect, canvasHeight: canvasHeight)
    ctx.saveGState()
    ctx.setFillColor(NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: cgBadge)
    ctx.restoreGState()
    drawCenteredTextTop(
        "\(item.number)",
        inTopRect: badgeTopRect,
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 12.5, weight: .bold),
        color: .white
    )

    drawTextTop(
        item.title,
        atTop: CGPoint(x: itemX + 34, y: itemTopY),
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 13.5, weight: .semibold),
        color: NSColor(white: 0.94, alpha: 1.0),
        maxWidth: colInnerW - 36
    )
    drawTextTop(
        item.summary,
        atTop: CGPoint(x: itemX + 34, y: itemTopY + 18),
        canvasHeight: canvasHeight,
        font: NSFont.systemFont(ofSize: 11.5, weight: .regular),
        color: NSColor(white: 0.62, alpha: 1.0),
        maxWidth: colInnerW - 36
    )
}

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode PNG")
}

try FileManager.default.createDirectory(
    at: URL(fileURLWithPath: outputRepoPath).deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try pngData.write(to: URL(fileURLWithPath: outputRepoPath))
try pngData.write(to: URL(fileURLWithPath: outputArtifactPath))

print("Generated composite (\(Int(canvasWidth))x\(Int(canvasHeight))) -> \(outputRepoPath)")
print("Copied composite to artifact -> \(outputArtifactPath)")
