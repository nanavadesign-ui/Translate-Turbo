#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation
import ImageIO

let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let sourceURL = cwd.appendingPathComponent("translator-turbo-brand/translator-turbo-brand/app-icon/ios-macos/turbo-icon-1024-opaque.png")
let outputURL = cwd.appendingPathComponent("windows/src/TranslateTurbo.App/Assets/AppIcon.ico")

guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let sourceCGImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
    fputs("Failed to load source image at \(sourceURL.path)\n", stderr)
    exit(1)
}

func renderSquirclePNG(size: Int, image: CGImage) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ),
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let inset = s * 0.05
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = bodyRect.width * 0.225
    let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    ctx.draw(image, in: bodyRect)
    ctx.restoreGState()

    // Subtle 1px rim for light Windows taskbar/Explorer contrast when size >= 32
    if size >= 32 {
        ctx.addPath(bodyPath)
        ctx.setStrokeColor(CGColor(red: 0.45, green: 0.46, blue: 0.55, alpha: 0.22))
        ctx.setLineWidth(max(1.0, s * 0.008))
        ctx.strokePath()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

func appendUInt16LE(_ data: inout Data, _ value: UInt16) {
    var le = value.littleEndian
    withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
}

func appendUInt32LE(_ data: inout Data, _ value: UInt32) {
    var le = value.littleEndian
    withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
}

let sizes = [16, 24, 32, 48, 64, 128, 256]
var entries: [(size: Int, png: Data)] = []

for size in sizes {
    guard let png = renderSquirclePNG(size: size, image: sourceCGImage) else {
        fputs("Failed to render \(size)px PNG\n", stderr)
        exit(1)
    }
    entries.append((size, png))
}

var ico = Data()
// ICONDIR header (6 bytes)
appendUInt16LE(&ico, 0)                      // idReserved
appendUInt16LE(&ico, 1)                      // idType = ICON
appendUInt16LE(&ico, UInt16(entries.count))  // idCount = 7

let directorySize = 6 + (16 * entries.count)
var offset = UInt32(directorySize)

for entry in entries {
    let dimByte: UInt8 = (entry.size >= 256) ? 0 : UInt8(entry.size)
    ico.append(dimByte)                      // bWidth
    ico.append(dimByte)                      // bHeight
    ico.append(0)                            // bColorCount
    ico.append(0)                            // bReserved
    appendUInt16LE(&ico, 1)                  // wPlanes
    appendUInt16LE(&ico, 32)                 // wBitCount
    appendUInt32LE(&ico, UInt32(entry.png.count))
    appendUInt32LE(&ico, offset)
    offset += UInt32(entry.png.count)
}

for entry in entries {
    ico.append(entry.png)
}

try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try ico.write(to: outputURL, options: .atomic)
print("Generated Windows ICO (\(entries.count) sizes, \(ico.count) bytes) -> \(outputURL.path)")
