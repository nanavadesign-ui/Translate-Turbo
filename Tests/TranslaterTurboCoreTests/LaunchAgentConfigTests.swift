import Foundation
import XCTest
@testable import TranslaterTurboCore

final class LaunchAgentConfigTests: XCTestCase {
    func testRenderPropertyListDataRoundTripsAllRequiredFields() throws {
        let executablePath = "/Applications/Translate Turbo.app/Contents/MacOS/TranslaterTurbo"
        let config = LaunchAgentConfig(executablePath: executablePath)

        let data = try config.renderPropertyListData()
        let plistObject = try PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        )
        let dict = try XCTUnwrap(plistObject as? [String: Any])

        XCTAssertEqual(dict["Label"] as? String, "com.translateturbo.agent")
        XCTAssertEqual(
            dict["ProgramArguments"] as? [String],
            [executablePath, "--background"]
        )
        XCTAssertEqual(dict["RunAtLoad"] as? Bool, true)
        XCTAssertEqual(dict["KeepAlive"] as? Bool, false)
        XCTAssertEqual(dict["ProcessType"] as? String, "Interactive")
        XCTAssertEqual(dict["LimitLoadToSessionType"] as? String, "Aqua")
    }

    func testPlistURLPointsIntoLibraryLaunchAgents() {
        let homeURL = URL(fileURLWithPath: "/Users/example", isDirectory: true)
        let plistURL = LaunchAgentConfig.plistURL(inHomeDirectory: homeURL)

        XCTAssertEqual(
            plistURL.path,
            "/Users/example/Library/LaunchAgents/com.translateturbo.agent.plist"
        )
    }

    @MainActor
    func testAppSettingsDefaultsBackgroundAndLaunchAtLoginToTrueAndPersistsOverrides() throws {
        let suiteName = "LaunchAgentConfigTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let initial = AppSettings(defaults: defaults)
        XCTAssertTrue(initial.keepRunningInBackground)
        XCTAssertTrue(initial.launchAtLogin)

        initial.keepRunningInBackground = false
        initial.launchAtLogin = false

        let reloaded = AppSettings(defaults: defaults)
        XCTAssertFalse(reloaded.keepRunningInBackground)
        XCTAssertFalse(reloaded.launchAtLogin)
    }
}
