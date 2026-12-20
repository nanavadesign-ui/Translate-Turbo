import AppKit
import Foundation
import SwiftUI

struct AboutView: View {
    let onOpenSettings: () -> Void

    private static let repoURL = URL(string: "https://github.com/nanavadesign-ui/Translate-Turbo")!

    private var heroImage: NSImage? {
        guard let url = Bundle.main.url(forResource: "AboutHero", withExtension: "jpg") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                if let heroImage {
                    Image(nsImage: heroImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 400, height: 128)
                        .clipped()
                } else {
                    Color(red: 0.09, green: 0.095, blue: 0.12)
                        .frame(width: 400, height: 128)
                }

                LinearGradient(
                    colors: [
                        Color.clear,
                        BrandTheme.surfaceDark.opacity(0.65),
                        BrandTheme.surfaceDark
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 56)
            }
            .frame(width: 400, height: 128)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    BrandLockupView(height: 24)
                    Spacer()
                    Text("v\(BrandTheme.appVersion) · Native macOS")
                        .font(.system(size: BrandTheme.TypeScale.meta, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Text("Instant on-device translation powered by Apple Translation.")
                    .font(.system(size: BrandTheme.TypeScale.body))
                    .foregroundStyle(.secondary)

                VStack(spacing: 0) {
                    specRow(label: "Engine", value: "Apple Translation (On-device)")
                    Divider().opacity(0.35)
                    HStack {
                        Text("Shortcuts")
                            .font(.system(size: BrandTheme.TypeScale.control, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        HStack(spacing: 5) {
                            KbdHint(key: "⌘C×2")
                            KbdHint(key: "⌥Space")
                            KbdHint(key: "⌘⇧N")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    Divider().opacity(0.35)
                    specRow(label: "Privacy", value: "100% Offline · Zero telemetry")
                }
                .turboCardGroup(cornerRadius: 9)

                HStack {
                    Button("GitHub") {
                        NSWorkspace.shared.open(Self.repoURL)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Button("Settings…") {
                        onOpenSettings()
                    }
                    .buttonStyle(TurboPrimaryButtonStyle(cornerRadius: 6.5, horizontalPadding: 13, verticalPadding: 4.5))
                    .font(.system(size: 12, weight: .semibold))
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, BrandTheme.Space.lg)
            .padding(.top, 8)
            .padding(.bottom, BrandTheme.Space.lg)
        }
        .frame(width: 400, height: 360)
        .background(BrandTheme.surfaceDark)
        .environment(\.colorScheme, .dark)
    }

    private func specRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: BrandTheme.TypeScale.control, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: BrandTheme.TypeScale.control, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}
