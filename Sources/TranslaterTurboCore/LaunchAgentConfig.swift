import Foundation

/// Pure configuration model for the macOS user LaunchAgent property list (`~/Library/LaunchAgents`).
public struct LaunchAgentConfig: Sendable, Equatable {
    public static let defaultLabel = "com.translateturbo.agent"

    public let label: String
    public let executablePath: String
    public let arguments: [String]
    public let runAtLoad: Bool
    public let keepAlive: Bool

    public init(
        label: String = LaunchAgentConfig.defaultLabel,
        executablePath: String,
        arguments: [String] = ["--background"],
        runAtLoad: Bool = true,
        keepAlive: Bool = false
    ) {
        self.label = label
        self.executablePath = executablePath
        self.arguments = arguments
        self.runAtLoad = runAtLoad
        self.keepAlive = keepAlive
    }

    public static func plistURL(inHomeDirectory homeURL: URL, label: String = defaultLabel) -> URL {
        homeURL
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist", isDirectory: false)
    }

    public func propertyListDictionary() -> [String: Any] {
        [
            "Label": label,
            "ProgramArguments": [executablePath] + arguments,
            "RunAtLoad": runAtLoad,
            "KeepAlive": keepAlive,
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua"
        ]
    }

    public func renderPropertyListData() throws -> Data {
        try PropertyListSerialization.data(
            fromPropertyList: propertyListDictionary(),
            format: .xml,
            options: 0
        )
    }
}
