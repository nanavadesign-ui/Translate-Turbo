import AppKit
import CoreGraphics
import Foundation

let args = Array(CommandLine.arguments.dropFirst())

func renderIcon(size: Int) -> Data? {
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

    let inset = s * 0.085
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = bodyRect.width * 0.225
    let bodyPath = CGPath(
        roundedRect: bodyRect,
        cornerWidth: corner,
        cornerHeight: corner,
        transform: nil
    )

    // Drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.045,
        color: CGColor(red: 0.02, green: 0.05, blue: 0.16, alpha: 0.42)
    )
    ctx.addPath(bodyPath)
    ctx.setFillColor(CGColor(red: 0.08, green: 0.18, blue: 0.48, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Background gradient inside squircle
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.06, green: 0.12, blue: 0.36, alpha: 1.0),
        CGColor(red: 0.11, green: 0.34, blue: 0.92, alpha: 1.0),
        CGColor(red: 0.05, green: 0.68, blue: 0.96, alpha: 1.0)
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.56, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: bodyRect.minX, y: bodyRect.minY),
            end: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY),
            options: []
        )
    }

    // Subtle top-left specular glow
    let glowColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.24),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: bodyRect.minX + bodyRect.width * 0.28, y: bodyRect.maxY - bodyRect.height * 0.22)
        ctx.drawRadialGradient(
            glow,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: bodyRect.width * 0.72,
            options: []
        )
    }

    if size >= 64 {
        let ringStroke = max(1.0, s * 0.014)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.18))
        ctx.setLineWidth(ringStroke)
        let ringRect = bodyRect.insetBy(dx: bodyRect.width * 0.14, dy: bodyRect.height * 0.14)
        ctx.strokeEllipse(in: ringRect)
    }

    // Turbo lightning bolt in center
    let cx = bodyRect.midX
    let cy = bodyRect.midY
    let w = bodyRect.width
    let h = bodyRect.height

    let bolt = CGMutablePath()
    bolt.move(to: CGPoint(x: cx + w * 0.05, y: cy + h * 0.30))
    bolt.addLine(to: CGPoint(x: cx - w * 0.19, y: cy - h * 0.02))
    bolt.addLine(to: CGPoint(x: cx - w * 0.01, y: cy - h * 0.02))
    bolt.addLine(to: CGPoint(x: cx - w * 0.07, y: cy - h * 0.30))
    bolt.addLine(to: CGPoint(x: cx + w * 0.19, y: cy + h * 0.03))
    bolt.addLine(to: CGPoint(x: cx + w * 0.01, y: cy + h * 0.03))
    bolt.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.012),
        blur: s * 0.04,
        color: CGColor(red: 0.02, green: 0.08, blue: 0.26, alpha: 0.45)
    )
    ctx.addPath(bolt)
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.98))
    ctx.fillPath()
    ctx.restoreGState()

    if size >= 32 {
        let strokeW = max(1.6, s * 0.038)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(strokeW)
        ctx.setStrokeColor(CGColor(red: 0.78, green: 0.96, blue: 1.0, alpha: 0.92))

        let tlArc = CGMutablePath()
        tlArc.move(to: CGPoint(x: cx - w * 0.27, y: cy + h * 0.08))
        tlArc.addQuadCurve(
            to: CGPoint(x: cx - w * 0.12, y: cy + h * 0.26),
            control: CGPoint(x: cx - w * 0.25, y: cy + h * 0.24)
        )
        ctx.addPath(tlArc)
        ctx.strokePath()

        let brArc = CGMutablePath()
        brArc.move(to: CGPoint(x: cx + w * 0.27, y: cy - h * 0.08))
        brArc.addQuadCurve(
            to: CGPoint(x: cx + w * 0.12, y: cy - h * 0.26),
            control: CGPoint(x: cx + w * 0.25, y: cy - h * 0.24)
        )
        ctx.addPath(brArc)
        ctx.strokePath()
    }

    ctx.addPath(bodyPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.28))
    ctx.setLineWidth(max(1.0, s * 0.015))
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

func appendBigEndian(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

if args.first == "--png" {
    guard args.count == 3, let size = Int(args[1]), size > 0 else {
        fputs("Usage: generate-icon.swift --png <size> <output.png>\n", stderr)
        exit(1)
    }
    let outputURL = URL(fileURLWithPath: args[2])
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    guard let png = renderIcon(size: size) else {
        fputs("Failed to render PNG at size \(size)\n", stderr)
        exit(1)
    }
    try png.write(to: outputURL)
    print("Generated \(outputURL.path) (\(png.count) bytes)")
} else {
    guard let outputPath = args.first else {
        fputs("Usage: generate-icon.swift <output.icns> | --png <size> <output.png>\n", stderr)
        exit(1)
    }
    let outputURL = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )

    let specs: [(osType: String, pixels: Int)] = [
        ("icp4", 16),
        ("ic11", 32),
        ("icp5", 32),
        ("ic12", 64),
        ("ic07", 128),
        ("ic13", 256),
        ("ic08", 256),
        ("ic14", 512),
        ("ic09", 512),
        ("ic10", 1024)
    ]

    var entriesData = Data()
    for spec in specs {
        guard let png = renderIcon(size: spec.pixels) else {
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
