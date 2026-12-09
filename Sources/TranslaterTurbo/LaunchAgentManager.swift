import Darwin
import Foundation
import ServiceManagement
import TranslaterTurboCore

@MainActor
enum LaunchAgentManager {
    enum AgentError: LocalizedError {
        case notAppBundle

        var errorDescription: String? {
            switch self {
            case .notAppBundle:
                return "Background login agent requires running Translate Turbo from an .app bundle (ideally in /Applications)."
            }
        }
    }

    static var plistURL: URL {
        LaunchAgentConfig.plistURL(inHomeDirectory: FileManager.default.homeDirectoryForCurrentUser)
    }

    static var isRunningFromInstalledApp: Bool {
        let bundlePath = Bundle.main.bundlePath
        guard bundlePath.hasSuffix(".app") else { return false }
        let userApplicationsPrefix = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
            .path + "/"
        return bundlePath.hasPrefix("/Applications/") || bundlePath.hasPrefix(userApplicationsPrefix)
    }

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    static func setEnabled(_ enabled: Bool) throws {
        let targetURL = plistURL
        let domainTarget = "gui/\(getuid())/\(LaunchAgentConfig.defaultLabel)"

        if enabled {
            guard Bundle.main.bundlePath.hasSuffix(".app"),
                  let executablePath = Bundle.main.executablePath else {
                throw AgentError.notAppBundle
            }

            let launchAgentsDir = targetURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: launchAgentsDir, withIntermediateDirectories: true)

            let data = try LaunchAgentConfig(executablePath: executablePath).renderPropertyListData()
            if (try? Data(contentsOf: targetURL)) != data {
                try data.write(to: targetURL, options: .atomic)
            }

            runLaunchctl(["enable", domainTarget])
            try? SMAppService.mainApp.unregister()
        } else {
            if FileManager.default.fileExists(atPath: targetURL.path) {
                try FileManager.default.removeItem(at: targetURL)
            }

            // Never run `launchctl bootout` here: if launched by launchd, bootout terminates this running process.
            runLaunchctl(["disable", domainTarget])
            try? SMAppService.mainApp.unregister()
        }
    }

    static func syncOnLaunch(enabled: Bool) {
        guard isRunningFromInstalledApp else { return }
        if enabled {
            try? setEnabled(true)
        } else if isInstalled {
            try? setEnabled(false)
        }
    }

    private static func runLaunchctl(_ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try? process.run()
        process.waitUntilExit()
    }
}
