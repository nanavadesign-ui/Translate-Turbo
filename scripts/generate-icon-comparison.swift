#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation

let cwd = FileManager.default.currentDirectoryPath
let flatSourcePath = cwd + "/translator-turbo-brand/translator-turbo-brand/app-icon/ios-macos/turbo-icon-1024-opaque.png"
let threeDSourcePath = cwd + "/assets/app-icon-3d-candidate.png"
let outputRepoPath = cwd + "/docs/comparisons/icon-before-after.png"
let outputArtifactPath = "/Users/bambook/.gemini/antigravity/brain/3cf62e38-6106-49f2-a150-5a8f895031a1/icon-before-after.png"

guard let flatImg = NSImage(contentsOfFile: flatSourcePath),
      let threeDImg = NSImage(contentsOfFile: threeDSourcePath) else {
    fatalError("Missing icon source files")
}

let width: CGFloat = 1400
let height: CGFloat = 820

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(width),
    pixelsHigh: Int(height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
),
let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
    fatalError("Failed to create bitmap")
}

func cgRectFromTop(_ x: CGFloat, _ topY: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: height - topY - h, width: w, height: h)
}

func drawSquircleIcon(_ image: NSImage, inTopRect topRect: CGRect, ctx: CGContext) {
    let rect = cgRectFromTop(topRect.minX, topRect.minY, topRect.width, topRect.height)
    let corner = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -rect.height * 0.03), blur: rect.height * 0.08, color: NSColor(white: 0, alpha: 0.40).cgColor)
    ctx.addPath(path)
    ctx.setFillColor(NSColor(white: 0.95, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
    ctx.restoreGState()
}

func drawCenteredText(_ text: String, topRect: CGRect, font: NSFont, color: NSColor) {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let sz = attr.size()
    let r = cgRectFromTop(topRect.minX, topRect.minY, topRect.width, topRect.height)
    attr.draw(at: CGPoint(x: r.minX + (r.width - sz.width) / 2, y: r.minY + (r.height - sz.height) / 2 + 1))
}

func drawText(_ text: String, x: CGFloat, topY: CGFloat, font: NSFont, color: NSColor) {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let sz = attr.size()
    let r = cgRectFromTop(x, topY, sz.width + 20, sz.height + 4)
    attr.draw(at: r.origin)
}

func drawBox(topRect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor, ctx: CGContext) {
    let r = cgRectFromTop(topRect.minX, topRect.minY, topRect.width, topRect.height)
    let p = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(p)
    ctx.setFillColor(fill.cgColor)
    ctx.fillPath()
    ctx.addPath(p)
    ctx.setStrokeColor(stroke.cgColor)
    ctx.setLineWidth(1)
    ctx.strokePath()
    ctx.restoreGState()
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext
ctx.interpolationQuality = .high

// Canvas background
ctx.setFillColor(NSColor(red: 0.06, green: 0.063, blue: 0.075, alpha: 1).cgColor)
ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

drawText("Translate Turbo — App Icon Comparison", x: 56, topY: 36, font: NSFont.systemFont(ofSize: 28, weight: .bold), color: .white)
drawText("Official Flat Vector (v1.7.0)  vs  Nano Banana 3D Acrylic Candidate (v1.8.0)", x: 56, topY: 76, font: NSFont.systemFont(ofSize: 15, weight: .regular), color: NSColor(white: 0.65, alpha: 1))

let cols: [(title: String, badgeBg: NSColor, badgeFg: NSColor, image: NSImage, x: CGFloat)] = [
    ("CURRENT · v1.7.0 Flat Vector", NSColor(white: 1.0, alpha: 0.08), NSColor(white: 0.85, alpha: 1.0), flatImg, 56),
    ("CANDIDATE · Nano Banana 3D", NSColor(red: 0.42, green: 0.23, blue: 1.0, alpha: 0.22), NSColor(red: 0.72, green: 0.62, blue: 1.0, alpha: 1.0), threeDImg, 736)
]

let panelW: CGFloat = 608
let panelH: CGFloat = 636
let panelTopY: CGFloat = 132

for col in cols {
    drawBox(
        topRect: CGRect(x: col.x, y: panelTopY, width: panelW, height: panelH),
        radius: 16,
        fill: NSColor(red: 0.095, green: 0.10, blue: 0.118, alpha: 1),
        stroke: NSColor(white: 1.0, alpha: 0.12),
        ctx: ctx
    )

    let pillRect = CGRect(x: col.x + 28, y: panelTopY + 24, width: 256, height: 30)
    drawBox(topRect: pillRect, radius: 7, fill: col.badgeBg, stroke: NSColor(white: 1.0, alpha: 0.14), ctx: ctx)
    drawCenteredText(col.title, topRect: pillRect, font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold), color: col.badgeFg)

    // Large hero squircle (256x256)
    let heroSize: CGFloat = 256
    drawSquircleIcon(col.image, inTopRect: CGRect(x: col.x + (panelW - heroSize) / 2, y: panelTopY + 84, width: heroSize, height: heroSize), ctx: ctx)

    // Dark Dock preview strip
    let darkStrip = CGRect(x: col.x + 28, y: panelTopY + 378, width: panelW - 56, height: 106)
    drawBox(topRect: darkStrip, radius: 12, fill: NSColor(red: 0.14, green: 0.145, blue: 0.17, alpha: 1), stroke: NSColor(white: 1.0, alpha: 0.10), ctx: ctx)
    drawText("macOS Dock (64 pt / 40 pt)", x: darkStrip.minX + 18, topY: darkStrip.minY + 14, font: NSFont.systemFont(ofSize: 11.5, weight: .medium), color: NSColor(white: 0.6, alpha: 1))
    drawSquircleIcon(col.image, inTopRect: CGRect(x: darkStrip.minX + 28, y: darkStrip.minY + 38, width: 54, height: 54), ctx: ctx)
    drawSquircleIcon(col.image, inTopRect: CGRect(x: darkStrip.minX + 106, y: darkStrip.minY + 46, width: 38, height: 38), ctx: ctx)

    // Light Finder preview strip
    let lightStrip = CGRect(x: col.x + 28, y: panelTopY + 502, width: panelW - 56, height: 106)
    drawBox(topRect: lightStrip, radius: 12, fill: NSColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1), stroke: NSColor(white: 1.0, alpha: 0.25), ctx: ctx)
    drawText("Light Finder / Spotlight (64 pt / 40 pt)", x: lightStrip.minX + 18, topY: lightStrip.minY + 14, font: NSFont.systemFont(ofSize: 11.5, weight: .medium), color: NSColor(white: 0.35, alpha: 1))
    drawSquircleIcon(col.image, inTopRect: CGRect(x: lightStrip.minX + 28, y: lightStrip.minY + 38, width: 54, height: 54), ctx: ctx)
    drawSquircleIcon(col.image, inTopRect: CGRect(x: lightStrip.minX + 106, y: lightStrip.minY + 46, width: 38, height: 38), ctx: ctx)
}

// Center arrow
drawCenteredText(
    "→",
    topRect: CGRect(x: 56 + panelW, y: panelTopY + panelH / 2 - 20, width: 72, height: 40),
    font: NSFont.systemFont(ofSize: 34, weight: .semibold),
    color: NSColor(red: 0.62, green: 0.50, blue: 1.0, alpha: 1.0)
)

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode icon comparison PNG")
}
try pngData.write(to: URL(fileURLWithPath: outputRepoPath))
try pngData.write(to: URL(fileURLWithPath: outputArtifactPath))
print("Generated icon comparison -> \(outputRepoPath)")
