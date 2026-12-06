import AppKit
import CoreGraphics
import Foundation
import ImageIO

let args = Array(CommandLine.arguments.dropFirst())

func parseOption(_ flag: String, from args: [String]) -> String? {
    guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else {
        return nil
    }
    return args[idx + 1]
}

func resolveSourceImageURL() -> URL {
    if let explicit = parseOption("--source", from: args) {
        return URL(fileURLWithPath: explicit)
    }
    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    return cwd.appendingPathComponent("translator-turbo-brand/translator-turbo-brand/app-icon/ios-macos/turbo-icon-1024-opaque.png")
}

func loadCGImage(from url: URL) -> CGImage? {
    if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
       let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) {
        return cgImage
    }
    if let nsImage = NSImage(contentsOf: url) {
        var rect = CGRect(origin: .zero, size: nsImage.size)
        return nsImage.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
    return nil
}

func renderIcon(size: Int, sourceImage: CGImage) -> Data? {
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
    ) else {
        return nil
    }

    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let inset = s * 0.085
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = bodyRect.width * 0.225
    let bodyPath = CGPath(
        roundedRect: bodyRect,
        cornerWidth: corner,
        cornerHeight: corner,
        transform: nil
    )

    // macOS app icon outer drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.042,
        color: CGColor(red: 0.03, green: 0.05, blue: 0.14, alpha: 0.34)
    )
    ctx.addPath(bodyPath)
    ctx.setFillColor(CGColor(red: 0.94, green: 0.94, blue: 0.95, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Draw custom artwork clipped inside squircle
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()

    // Draw artwork 1:1 inside squircle so official brand padding stays intact
    let zoom: CGFloat = 1.0
    let drawW = bodyRect.width * zoom
    let drawH = bodyRect.height * zoom
    let drawRect = CGRect(
        x: bodyRect.midX - drawW * 0.5,
        y: bodyRect.midY - drawH * 0.5,
        width: drawW,
        height: drawH
    )
    ctx.draw(sourceImage, in: drawRect)

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

func renderTemplateIcon(size: Int, sourceImage: CGImage) -> Data? {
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
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)
    else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    let inset = s * 0.08
    let drawRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    ctx.draw(sourceImage, in: drawRect)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

func appendBigEndian(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let sourceURL = resolveSourceImageURL()
guard let sourceCGImage = loadCGImage(from: sourceURL) else {
    fputs("Failed to load logo source image at \(sourceURL.path)\n", stderr)
    exit(1)
}

if let templateSizeStr = parseOption("--template", from: args),
   let size = Int(templateSizeStr), size > 0 {
    guard let outputPath = args.last else {
        fputs("Usage: generate-icon.swift [--source <imgPath>] --template <size> <output.png>\n", stderr)
        exit(1)
    }
    let outputURL = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    guard let png = renderTemplateIcon(size: size, sourceImage: sourceCGImage) else {
        fputs("Failed to render template PNG at size \(size)\n", stderr)
        exit(1)
    }
    try png.write(to: outputURL)
    print("Generated \(outputURL.path) (\(png.count) bytes)")
} else if let pngSizeStr = parseOption("--png", from: args),
   let size = Int(pngSizeStr), size > 0 {
    // Expect last argument as output PNG path
    guard let outputPath = args.last else {
        fputs("Usage: generate-icon.swift [--source <imgPath>] --png <size> <output.png>\n", stderr)
        exit(1)
    }
    let outputURL = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    guard let png = renderIcon(size: size, sourceImage: sourceCGImage) else {
        fputs("Failed to render PNG at size \(size)\n", stderr)
        exit(1)
    }
    try png.write(to: outputURL)
    print("Generated \(outputURL.path) (\(png.count) bytes)")
} else {
    // Last argument that isn't a flag value is output.icns
    var outputPath: String?
    var i = 0
    while i < args.count {
        if args[i] == "--source" {
            i += 2
            continue
        }
        outputPath = args[i]
        i += 1
    }
    guard let outputPath else {
        fputs("Usage: generate-icon.swift [--source <imgPath>] <output.icns>\n", stderr)
        exit(1)
    }
    let outputURL = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )

    // Compact high-DPI ICNS chunk set (verified cleanly by iconutil)
    let specs: [(osType: String, pixels: Int)] = [
        ("icp4", 16),
        ("icp5", 32),
        ("ic12", 64),
        ("ic07", 128),
        ("ic08", 256),
        ("ic09", 512),
        ("ic10", 1024)
    ]

    var entriesData = Data()
    for spec in specs {
        guard let png = renderIcon(size: spec.pixels, sourceImage: sourceCGImage) else {
            fputs("Failed to render icon \(spec.osType)\n", stderr)
            exit(1)
        }
        guard let typeBytes = spec.osType.data(using: .ascii), typeBytes.count == 4 else {
            fputs("Invalid OSType \(spec.osType)\n", stderr)
            exit(1)
        }
        entriesData.append(typeBytes)
        appendBigEndian(UInt32(8 + png.count), to: &entriesData)
        entriesData.append(png)
    }

    var icnsData = Data()
    icnsData.append(contentsOf: [0x69, 0x63, 0x6E, 0x73]) // "icns"
    appendBigEndian(UInt32(8 + entriesData.count), to: &icnsData)
    icnsData.append(entriesData)

    try icnsData.write(to: outputURL)
    print("Generated \(outputURL.path) (\(icnsData.count) bytes)")
}
