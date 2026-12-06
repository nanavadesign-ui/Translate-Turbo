import Foundation

/// Pure state machine for detecting rapid double-Command+C keypresses using hardware keyCode.
public struct DoubleTapDetector: Sendable {
    public struct KeyEventInfo: Sendable {
        public let keyCode: UInt16
        public let isCommandOnly: Bool
        public let isAutoRepeat: Bool
        public let timestamp: TimeInterval

        public init(
            keyCode: UInt16,
            isCommandOnly: Bool,
            isAutoRepeat: Bool,
            timestamp: TimeInterval
        ) {
            self.keyCode = keyCode
            self.isCommandOnly = isCommandOnly
            self.isAutoRepeat = isAutoRepeat
            self.timestamp = timestamp
        }
    }

    public enum Action: Equatable, Sendable {
        case ignore
        case firstCopy
        case triggerDoubleCopy
    }

    /// Carbon hardware keyCode for ANSI 'C' (independent of RU/DE/EN keyboard layout).
    public static let keyCodeC: UInt16 = 8

    public var windowSeconds: TimeInterval
    private var lastFirstCopyTimestamp: TimeInterval?

    public init(windowSeconds: TimeInterval = 0.40) {
        self.windowSeconds = max(0.15, windowSeconds)
    }

    public mutating func process(_ event: KeyEventInfo) -> Action {
        if event.isAutoRepeat {
            return .ignore
        }

        guard event.keyCode == Self.keyCodeC, event.isCommandOnly else {
            lastFirstCopyTimestamp = nil
            return .ignore
        }

        if let previous = lastFirstCopyTimestamp {
            let delta = event.timestamp - previous
            if delta >= 0 && delta <= windowSeconds {
                lastFirstCopyTimestamp = nil
                return .triggerDoubleCopy
            }
        }

        lastFirstCopyTimestamp = event.timestamp
        return .firstCopy
    }

    public mutating func reset() {
        lastFirstCopyTimestamp = nil
    }
}
