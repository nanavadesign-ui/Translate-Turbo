import XCTest
@testable import TranslaterTurboCore

final class DoubleTapDetectorTests: XCTestCase {
    func testRapidDoubleCopyTriggers() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        let first = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 10.00)
        )
        let second = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 10.22)
        )

        XCTAssertEqual(first, .firstCopy)
        XCTAssertEqual(second, .triggerDoubleCopy)
    }

    func testSlowDoubleCopyDoesNotTrigger() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        let first = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 10.00)
        )
        let second = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 10.65)
        )

        XCTAssertEqual(first, .firstCopy)
        XCTAssertEqual(second, .firstCopy)
    }

    func testAutoRepeatIsIgnored() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        let first = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 1.00)
        )
        let held = detector.process(
            .init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: true, timestamp: 1.15)
        )

        XCTAssertEqual(first, .firstCopy)
        XCTAssertEqual(held, .ignore)
    }

    func testExtraModifiersResetAndIgnore() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 1.0)),
            .firstCopy
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: false, isAutoRepeat: false, timestamp: 1.1)),
            .ignore
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 1.2)),
            .firstCopy
        )
    }

    func testInterveningKeyResetsSequence() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 2.0)),
            .firstCopy
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: 9, isCommandOnly: true, isAutoRepeat: false, timestamp: 2.1)),
            .ignore
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 2.2)),
            .firstCopy
        )
    }

    func testTripleCopyDoesNotFireTwice() {
        var detector = DoubleTapDetector(windowSeconds: 0.40)

        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 5.00)),
            .firstCopy
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 5.12)),
            .triggerDoubleCopy
        )
        XCTAssertEqual(
            detector.process(.init(keyCode: DoubleTapDetector.keyCodeC, isCommandOnly: true, isAutoRepeat: false, timestamp: 5.25)),
            .firstCopy
        )
    }
}
