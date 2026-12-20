import AppKit
import SwiftUI

/// Official brand color tokens, version metadata, and shared macOS UI primitives.
enum BrandTheme {
    // Light-surface tokens ("Ultraviolet + Spark")
    static let violet = Color(red: 0x6C / 255.0, green: 0x3B / 255.0, blue: 0xFF / 255.0)
    static let pink = Color(red: 1.0, green: 0x3D / 255.0, blue: 0x8B / 255.0)
    static let spark = Color(red: 1.0, green: 0xC9 / 255.0, blue: 0x3C / 255.0)
    static let deepInk = Color(red: 0x1B / 255.0, green: 0x12 / 255.0, blue: 0x50 / 255.0)

    // Dark-surface bright tokens
    static let violetBright = Color(red: 0x8F / 255.0, green: 0x6B / 255.0, blue: 1.0)
    static let pinkBright = Color(red: 1.0, green: 0x5F / 255.0, blue: 0xA0 / 255.0)
    static let sparkBright = Color(red: 1.0, green: 0xD2 / 255.0, blue: 0x5E / 255.0)

    static let fallbackVersion = "2.0.0"

    static var appVersion: String {
        let info = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        if let info, !info.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return info
        }
        return fallbackVersion
    }

    static func accent(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? violetBright : violet
    }

    /// High-contrast accent text color for active pills, chips, and badges on both themes.
    static func accentText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0xCF / 255.0, green: 0xC0 / 255.0, blue: 1.0)
            : Color(red: 0x56 / 255.0, green: 0x26 / 255.0, blue: 0xE6 / 255.0)
    }

    static func accentSoft(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? violetBright.opacity(0.24) : violet.opacity(0.11)
    }

    static func accentBorder(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? violetBright.opacity(0.50) : violet.opacity(0.32)
    }

    static let hairline = Color.primary.opacity(0.11)
    static let divider = Color.primary.opacity(0.085)
    static let subtleFill = Color.primary.opacity(0.045)
    static let hoverFill = Color.primary.opacity(0.095)
    static let inputFill = Color.primary.opacity(0.030)
    static let surfaceDark = Color(red: 0.082, green: 0.086, blue: 0.106)
    static let surfaceDarkElevated = Color(red: 0.112, green: 0.117, blue: 0.145)

    static func cardFill(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.040) : Color.black.opacity(0.028)
    }

    static func surfaceBorderTop(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.22) : Color.white.opacity(0.75)
    }

    static func surfaceBorderBottom(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.065) : Color.black.opacity(0.11)
    }

    enum TypeScale {
        static let micro: CGFloat = 10.5
        static let meta: CGFloat = 11
        static let control: CGFloat = 12
        static let body: CGFloat = 13
        static let content: CGFloat = 15.5
        static let title: CGFloat = 18
    }

    enum Space {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
    }
}

// MARK: - Shared Panel Surface & Controls

extension View {
    /// Unified frosted floating panel surface with a luminous specular top-edge hairline.
    func turboPanelSurface(isStaticPreview: Bool, cornerRadius: CGFloat) -> some View {
        modifier(TurboPanelSurfaceModifier(isStaticPreview: isStaticPreview, cornerRadius: cornerRadius))
    }
}

private struct TurboPanelSurfaceModifier: ViewModifier {
    let isStaticPreview: Bool
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = colorScheme == .dark

        content
            .background {
                ZStack(alignment: .top) {
                    if isStaticPreview {
                        if isDark {
                            LinearGradient(
                                colors: [BrandTheme.surfaceDarkElevated, BrandTheme.surfaceDark],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else {
                            LinearGradient(
                                colors: [Color(red: 0.992, green: 0.992, blue: 1.0), Color(red: 0.955, green: 0.957, blue: 0.972)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    } else {
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .overlay(
                                Color(nsColor: .windowBackgroundColor)
                                    .opacity(isDark ? 0.38 : 0.56)
                            )
                    }

                    // Restrained ambient brand glow anchored gently under the top edge.
                    RadialGradient(
                        colors: [
                            BrandTheme.accent(for: colorScheme).opacity(isDark ? 0.11 : 0.055),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.18, y: -0.05),
                        startRadius: 12,
                        endRadius: 290
                    )
                    .allowsHitTesting(false)

                    // Subtle top-edge inner specular sheen.
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.09 : 0.55),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 1.5)
                    .allowsHitTesting(false)
                }
            }
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            BrandTheme.surfaceBorderTop(for: colorScheme),
                            BrandTheme.surfaceBorderBottom(for: colorScheme)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
    }
}

/// Crafted primary action button with Ultraviolet fill and delicate top specular sheen.
struct TurboPrimaryButtonStyle: ButtonStyle {
    var tint: Color = BrandTheme.violet
    var cornerRadius: CGFloat = 7
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 5
    var isDisabled: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                ZStack {
                    shape.fill(tint.opacity(isDisabled ? 0.40 : (configuration.isPressed ? 0.86 : 1.0)))
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(isDisabled ? 0.06 : 0.18), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(isDisabled ? 0.06 : 0.28), Color.black.opacity(0.12)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
            )
            .scaleEffect(reduceMotion || isDisabled ? 1 : (configuration.isPressed ? 0.96 : 1))
            .animation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

/// Subtle grouped container with uniform corner radius and hairline border.
extension View {
    func turboCardGroup(cornerRadius: CGFloat = 10) -> some View {
        modifier(TurboCardGroupModifier(cornerRadius: cornerRadius))
    }
}

private struct TurboCardGroupModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(BrandTheme.cardFill(for: colorScheme), in: shape)
            .overlay(
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.085),
                    lineWidth: 0.85
                )
            )
    }
}

/// Tactile toolbar/card icon button with subtle hover pill, press spring, and optional active tint.
struct PanelIconButton: View {
    let systemName: String
    var iconSize: CGFloat = 11.5
    var frameSize: CGFloat = 24
    var isActive: Bool = false
    var activeColor: Color? = nil
    var weight: Font.Weight = .medium
    var badgeCount: Int? = nil
    var isDisabled: Bool = false
    let accessibilityLabel: String
    let helpText: String
    let action: () -> Void

    @State private var isHovering = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tint = activeColor ?? BrandTheme.accent(for: colorScheme)
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: weight))
                    .foregroundStyle(
                        isActive ? tint : (isHovering ? Color.primary : Color.secondary)
                    )
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: frameSize, height: frameSize)

                if let badgeCount, badgeCount > 0 {
                    Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                        .font(.system(size: 8.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(colorScheme == .dark ? BrandTheme.surfaceDark : .white)
                        .padding(.horizontal, 3.5)
                        .frame(minWidth: 13, minHeight: 13)
                        .background(tint, in: Capsule())
                        .offset(x: 3, y: -2)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        isActive
                            ? tint.opacity(colorScheme == .dark ? 0.18 : 0.11)
                            : (isHovering ? BrandTheme.hoverFill : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        isActive
                            ? tint.opacity(colorScheme == .dark ? 0.32 : 0.22)
                            : (isHovering ? BrandTheme.hairline : Color.clear),
                        lineWidth: 0.65
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(TactileScaleButtonStyle(reduceMotion: reduceMotion))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help(helpText)
        .accessibilityLabel(accessibilityLabel)
    }
}

struct TactileScaleButtonStyle: ButtonStyle {
    var reduceMotion: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.92 : 1))
            .animation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

struct PanelVerticalDivider: View {
    var height: CGFloat = 14

    var body: some View {
        Rectangle()
            .fill(BrandTheme.hairline)
            .frame(width: 1, height: height)
            .padding(.horizontal, 2)
    }
}

/// Crisp physical-feeling keyboard shortcut hint combining a keycap and quiet label.
struct KbdHint: View {
    let key: String
    var label: String? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        let keyColor = isDark ? Color.white.opacity(0.78) : Color.black.opacity(0.72)
        let fillColor = isDark ? Color.white.opacity(0.065) : Color.white.opacity(0.9)
        let borderColor = isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.14)
        let shadowColor = Color.black.opacity(isDark ? 0.35 : 0.08)
        let shape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)

        HStack(spacing: 4.5) {
            Text(key)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(keyColor)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(shape.fill(fillColor))
                .overlay(shape.strokeBorder(borderColor, lineWidth: 0.75))
                .shadow(color: shadowColor, radius: 0, y: 1)

            if let label {
                Text(label)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary.opacity(0.88))
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Indeterminate sleek shimmer progress bar rendered under headers while translating.
struct TranslatingHairlineBar: View {
    @State private var phase: CGFloat = -0.35
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let barW = max(60, w * 0.32)
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(BrandTheme.accent(for: colorScheme).opacity(0.14))
                LinearGradient(
                    colors: [
                        Color.clear,
                        BrandTheme.accent(for: colorScheme).opacity(0.95),
                        BrandTheme.pinkBright.opacity(0.75),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: barW)
                .offset(x: reduceMotion ? (w - barW) * 0.5 : phase * (w + barW) - barW)
            }
        }
        .frame(height: 1.5)
        .clipped()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: false)) {
                phase = 1.25
            }
        }
    }
}

struct ToastPill: View {
    let message: String
    var systemImage: String = "checkmark.circle.fill"

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Label(message, systemImage: systemImage)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.primary)
            .symbolRenderingMode(.hierarchical)
            .padding(.horizontal, 11)
            .padding(.vertical, 5.5)
            .background(.regularMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08), lineWidth: 0.75)
            )
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.34 : 0.14), radius: 10, y: 4)
            .tint(BrandTheme.accent(for: colorScheme))
    }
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
            ? "lockup-dark-512.png"
            : "lockup-light-512.png"
        let localURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("assets/brand")
            .appendingPathComponent(filename)
        if let fileImage = NSImage(contentsOf: localURL) {
            return fileImage
        }

        return NSApp?.applicationIconImage ?? NSImage(size: NSSize(width: height, height: height))
    }
}
