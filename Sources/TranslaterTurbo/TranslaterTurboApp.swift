import AppKit
import Foundation

extension Notification.Name {
    static let translateTurboReopenWindow = Notification.Name("com.translateturbo.app.reopen")
}

@main
enum TranslaterTurboMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if let flagIndex = args.firstIndex(of: "--render-screenshots"),
           flagIndex + 1 < args.count {
            let outputDir = args[flagIndex + 1]
            let scheme: ScreenshotColorScheme = args.contains("--light") ? .light : .dark
            do {
                try ScreenshotGenerator.renderAll(to: outputDir, scheme: scheme)
                return
            } catch {
                fputs("Failed to render screenshots: \(error)\n", stderr)
                exit(1)
            }
        }

        if let bundleID = Bundle.main.bundleIdentifier {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let runningPeers = NSRunningApplication
                .runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID && !$0.isTerminated }

            if let existing = runningPeers.first {
                if !args.contains("--background") {
                    DistributedNotificationCenter.default().postNotificationName(
                        .translateTurboReopenWindow,
                        object: nil,
                        userInfo: nil,
                        deliverImmediately: true
                    )
                    existing.activate(options: [.activateAllWindows])
                }
                return
            }
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
