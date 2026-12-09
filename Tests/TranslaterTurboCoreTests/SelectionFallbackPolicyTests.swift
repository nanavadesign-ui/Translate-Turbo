import XCTest
@testable import TranslaterTurboCore

final class SelectionFallbackPolicyTests: XCTestCase {
    func testBrowsersUseCopyFallback() {
        XCTAssertTrue(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.google.Chrome"))
        XCTAssertTrue(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "company.thebrowser.Browser"))
        XCTAssertTrue(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "org.mozilla.firefox"))
        XCTAssertTrue(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.microsoft.edgemac"))
    }

    func testNativeAndCreativeAppsNeverGetCopyFallback() {
        // Sending ⌘C after mouse drags in these would copy files, layers or pixels.
        XCTAssertFalse(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.apple.finder"))
        XCTAssertFalse(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.adobe.Photoshop"))
        XCTAssertFalse(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.figma.Desktop"))
        XCTAssertFalse(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: "com.apple.TextEdit"))
    }

    func testMissingBundleIdentifierIsNotAllowed() {
        XCTAssertFalse(SelectionFallbackPolicy.usesCopyFallback(bundleIdentifier: nil))
    }
}
