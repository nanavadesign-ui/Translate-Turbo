import XCTest
@testable import TranslaterTurboCore

final class SelectionIconSettingTests: XCTestCase {
    @MainActor
    func testSelectionIconIsOnByDefaultAndPersistsOverride() throws {
        let suiteName = "SelectionIconSettingTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let initial = AppSettings(defaults: defaults)
        XCTAssertTrue(initial.showSelectionTranslateIcon)

        initial.showSelectionTranslateIcon = false

        let reloaded = AppSettings(defaults: defaults)
        XCTAssertFalse(reloaded.showSelectionTranslateIcon)
    }
}
