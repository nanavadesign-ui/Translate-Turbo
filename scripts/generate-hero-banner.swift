#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation

let cwd = FileManager.default.currentDirectoryPath
let backdropPath = cwd + "/assets/hero-backdrop-raw.png"
let cardShotPath = cwd + "/docs/screenshots/quick-card.png"
let iconPath = cwd + "/docs/assets/app-icon.png"
let outputRepoPath = cwd + "/docs/assets/hero-banner.png"
let outputArtifactPath = "/Users/bambook/.gemini/antigravity/brain/3cf62e38-6106-49f2-a150-5a8f895031a1/hero-banner.png"

guard let backdrop = NSImage(contentsOfFile: backdropPath),
      let cardShot = NSImage(contentsOfFile: cardShotPath),
      let appIcon = NSImage(contentsOfFile: iconPath) else {
    fatalError("Missing input image for hero banner")
}

let width: CGFloat = 1280
let height: CGFloat = 640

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
    fatalError("Failed to create bitmap context")
}

func cgRectFromTop(_ x: CGFloat, _ topY: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: height - topY - h, width: w, height: h)
}

func drawTextTop(_ text: String, x: CGFloat, topY: CGFloat, maxW: CGFloat, font: NSFont, color: NSColor) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let attr = NSAttributedString(string: text, attributes: attrs)
    let bounds = attr.boundingRect(with: CGSize(width: maxW, height: 400), options: [.usesLineFragmentOrigin])
    let rect = cgRectFromTop(x, topY, maxW, ceil(bounds.height) + 4)
    attr.draw(with: rect, options: [.usesLineFragmentOrigin])
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext
ctx.interpolationQuality = .high

// 1. Background image aspect-fill 1280x640
let bgSize = backdrop.size
let bgAspect = bgSize.width / max(1, bgSize.height)
let targetAspect = width / height
let drawRect: CGRect
if bgAspect > targetAspect {
    let drawW = height * bgAspect
    drawRect = CGRect(x: (width - drawW) / 2, y: 0, width: drawW, height: height)
} else {
    let drawH = width / bgAspect
    drawRect = CGRect(x: 0, y: (height - drawH) / 2, width: width, height: drawH)
}
backdrop.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)

// Subtle left readability gradient vignette
let vignetteColors = [
    NSColor(red: 0.055, green: 0.058, blue: 0.075, alpha: 0.88).cgColor,
    NSColor(red: 0.055, green: 0.058, blue: 0.075, alpha: 0.35).cgColor,
    NSColor.clear.cgColor
] as CFArray
if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: vignetteColors, locations: [0.0, 0.55, 1.0]) {
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: height / 2), end: CGPoint(x: width * 0.8, y: height / 2), options: [])
}

// 2. Left Column Copy & Brand
let leftX: CGFloat = 68

// App Icon badge + version tag
let iconRect = cgRectFromTop(leftX, 138, 56, 56)
appIcon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)

let pillRect = cgRectFromTop(leftX + 72, 152, 160, 28)
let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
ctx.saveGState()
ctx.addPath(pillPath)
ctx.setFillColor(NSColor(white: 1.0, alpha: 0.07).cgColor)
ctx.fillPath()
ctx.addPath(pillPath)
ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.16).cgColor)
ctx.setLineWidth(1)
ctx.strokePath()
ctx.restoreGState()

let verAttr = NSAttributedString(
    string: "v1.8.0 · macOS",
    attributes: [
        .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold),
        .foregroundColor: NSColor(white: 0.88, alpha: 1.0)
    ]
)
let verSize = verAttr.size()
verAttr.draw(at: CGPoint(x: pillRect.minX + (pillRect.width - verSize.width) / 2, y: pillRect.minY + (pillRect.height - verSize.height) / 2 + 1))

drawTextTop(
    "Translate Turbo",
    x: leftX,
    topY: 218,
    maxW: 520,
    font: NSFont.systemFont(ofSize: 48, weight: .bold),
    color: .white
)

drawTextTop(
    "Press ⌘C twice anywhere on your Mac for an instant\noffline translation right beside your selection.",
    x: leftX,
    topY: 288,
    maxW: 520,
    font: NSFont.systemFont(ofSize: 20, weight: .regular),
    color: NSColor(white: 0.76, alpha: 1.0)
)

// Spec pills row
let specs = ["100% On-Device", "120 Hz Quick Card", "1.6 MB Native"]
var pillCursorX = leftX
for spec in specs {
    let labelAttr = NSAttributedString(
        string: spec,
        attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12.5, weight: .medium),
            .foregroundColor: NSColor(white: 0.86, alpha: 1.0)
        ]
    )
    let sz = labelAttr.size()
    let w = sz.width + 24
    let r = cgRectFromTop(pillCursorX, 376, w, 30)
    let p = CGPath(roundedRect: r, cornerWidth: 7, cornerHeight: 7, transform: nil)
    ctx.saveGState()
    ctx.addPath(p)
    ctx.setFillColor(NSColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 0.85).cgColor)
    ctx.fillPath()
    ctx.addPath(p)
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.14).cgColor)
    ctx.setLineWidth(1)
    ctx.strokePath()
    ctx.restoreGState()
    labelAttr.draw(at: CGPoint(x: r.minX + 12, y: r.minY + (r.height - sz.height) / 2 + 1))
    pillCursorX += w + 10
}

// 3. Right Showcase Card (live quick-card preview framed cleanly)
let cardW: CGFloat = 550
let cardH: CGFloat = round(cardW * (cardShot.size.height / max(1, cardShot.size.width)))
let cardTopY = round((height - cardH) / 2)
let cardRect = cgRectFromTop(width - cardW - 56, cardTopY, cardW, cardH)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: NSColor(white: 0, alpha: 0.65).cgColor)
let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
ctx.addPath(cardPath)
ctx.setFillColor(NSColor(red: 0.07, green: 0.075, blue: 0.09, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(cardPath)
ctx.clip()
cardShot.draw(in: cardRect, from: .zero, operation: .sourceOver, fraction: 1.0)
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(cardPath)
ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.18).cgColor)
ctx.setLineWidth(1.2)
ctx.strokePath()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode hero banner PNG")
}

try pngData.write(to: URL(fileURLWithPath: outputRepoPath))
try pngData.write(to: URL(fileURLWithPath: outputArtifactPath))
print("Generated hero banner -> \(outputRepoPath)")
