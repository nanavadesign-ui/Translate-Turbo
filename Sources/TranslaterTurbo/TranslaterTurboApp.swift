import AppKit
import Foundation

@main
enum TranslaterTurboMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if let flagIndex = args.firstIndex(of: "--render-screenshots"),
           flagIndex + 1 < args.count {
            let outputDir = args[flagIndex + 1]
            do {
                try ScreenshotGenerator.renderAll(to: outputDir)
                return
            } catch {
                fputs("Failed to render screenshots: \(error)\n", stderr)
                exit(1)
            }
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
