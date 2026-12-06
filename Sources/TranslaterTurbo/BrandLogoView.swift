import SwiftUI

/// Pure SwiftUI vector representation of the Translate Turbo interlocking speech-bubble logo (`A ⇄ 文`).
struct BrandLogoView: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            // Left cobalt glass speech bubble ("A")
            LeftBubbleShape()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.25, green: 0.47, blue: 1.0),
                            Color(red: 0.12, green: 0.26, blue: 0.94),
                            Color(red: 0.07, green: 0.15, blue: 0.72)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    LeftBubbleShape()
                        .strokeBorder(Color.white.opacity(0.45), lineWidth: max(0.7, size * 0.02))
                )
                .shadow(color: Color.black.opacity(0.25), radius: size * 0.06, y: size * 0.03)

            // Right translucent coral-orange open C-bubble ("文")
            RightOpenBubbleShape()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.52, blue: 0.39),
                            Color(red: 0.96, green: 0.29, blue: 0.18),
                            Color(red: 0.84, green: 0.17, blue: 0.09)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .opacity(0.92)
                .overlay(
                    RightOpenBubbleShape()
                        .strokeBorder(Color.white.opacity(0.42), lineWidth: max(0.7, size * 0.02))
                )
                .shadow(color: Color.black.opacity(0.22), radius: size * 0.05, y: size * 0.025)

            // "A" glyph
            Text("A")
                .font(.system(size: size * 0.24, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .offset(x: -size * 0.225, y: -size * 0.01)

            // "文" glyph
            Text("文")
                .font(.system(size: size * 0.235, weight: .semibold))
                .foregroundStyle(.white)
                .offset(x: size * 0.225, y: -size * 0.01)

            // Bidirectional curved swap arrows in the overlap
            SwapArrowsShape()
                .stroke(
                    Color.white.opacity(0.96),
                    style: StrokeStyle(
                        lineWidth: max(1.0, size * 0.024),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Translate Turbo Logo")
    }
}

private struct LeftBubbleShape: InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + nx * r.width, y: r.minY + ny * r.height)
        }

        var path = Path()
        path.move(to: pt(0.35, 0.22))
        path.addCurve(to: pt(0.08, 0.48), control1: pt(0.20, 0.22), control2: pt(0.08, 0.34))
        path.addCurve(to: pt(0.18, 0.70), control1: pt(0.08, 0.57), control2: pt(0.12, 0.64))
        path.addLine(to: pt(0.15, 0.82))
        path.addCurve(to: pt(0.19, 0.84), control1: pt(0.145, 0.84), control2: pt(0.17, 0.85))
        path.addLine(to: pt(0.28, 0.77))
        path.addCurve(to: pt(0.35, 0.78), control1: pt(0.30, 0.778), control2: pt(0.325, 0.78))
        path.addCurve(to: pt(0.61, 0.50), control1: pt(0.50, 0.78), control2: pt(0.61, 0.66))
        path.addCurve(to: pt(0.35, 0.22), control1: pt(0.61, 0.34), control2: pt(0.50, 0.22))
        path.closeSubpath()
        return path
    }
}

private struct RightOpenBubbleShape: InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + nx * r.width, y: r.minY + ny * r.height)
        }

        var path = Path()
        path.move(to: pt(0.89, 0.35))
        path.addCurve(to: pt(0.66, 0.22), control1: pt(0.84, 0.27), control2: pt(0.76, 0.22))
        path.addCurve(to: pt(0.40, 0.50), control1: pt(0.51, 0.22), control2: pt(0.40, 0.34))
        path.addCurve(to: pt(0.66, 0.78), control1: pt(0.40, 0.66), control2: pt(0.51, 0.78))
        path.addCurve(to: pt(0.73, 0.77), control1: pt(0.685, 0.78), control2: pt(0.71, 0.778))
        path.addLine(to: pt(0.82, 0.84))
        path.addCurve(to: pt(0.86, 0.82), control1: pt(0.84, 0.85), control2: pt(0.865, 0.84))
        path.addLine(to: pt(0.83, 0.70))
        path.addCurve(to: pt(0.90, 0.61), control1: pt(0.86, 0.675), control2: pt(0.885, 0.645))
        path.addLine(to: pt(0.80, 0.57))
        path.addCurve(to: pt(0.66, 0.68), control1: pt(0.775, 0.64), control2: pt(0.725, 0.68))
        path.addCurve(to: pt(0.50, 0.50), control1: pt(0.57, 0.68), control2: pt(0.50, 0.60))
        path.addCurve(to: pt(0.66, 0.32), control1: pt(0.50, 0.40), control2: pt(0.57, 0.32))
        path.addCurve(to: pt(0.80, 0.41), control1: pt(0.72, 0.32), control2: pt(0.77, 0.355))
        path.closeSubpath()
        return path
    }
}

private struct SwapArrowsShape: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + nx * rect.width, y: rect.minY + ny * rect.height)
        }

        var path = Path()
        // Top left-to-right arc + head
        path.move(to: pt(0.455, 0.465))
        path.addQuadCurve(to: pt(0.545, 0.465), control: pt(0.50, 0.43))
        path.move(to: pt(0.525, 0.445))
        path.addLine(to: pt(0.545, 0.465))
        path.addLine(to: pt(0.522, 0.48))

        // Bottom right-to-left arc + head
        path.move(to: pt(0.545, 0.535))
        path.addQuadCurve(to: pt(0.455, 0.535), control: pt(0.50, 0.57))
        path.move(to: pt(0.475, 0.555))
        path.addLine(to: pt(0.455, 0.535))
        path.addLine(to: pt(0.478, 0.52))
        return path
    }
}
