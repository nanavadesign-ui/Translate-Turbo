import Foundation

public struct TranslationCacheKey: Hashable, Sendable {
    public let text: String
    public let sourceCode: String
    public let targetCode: String
    public let speedMode: TranslationSpeedMode

    public init(
        text: String,
        sourceCode: String,
        targetCode: String,
        speedMode: TranslationSpeedMode
    ) {
        self.text = text
        self.sourceCode = sourceCode
        self.targetCode = targetCode
        self.speedMode = speedMode
    }
}

/// Bounded in-memory LRU cache for instant 0ms repeat and language-toggle translations.
public struct TranslationCache: Sendable {
    public let capacity: Int
    private var storage: [TranslationCacheKey: String] = [:]
    private var lruOrder: [TranslationCacheKey] = []

    public init(capacity: Int = 200) {
        self.capacity = max(1, capacity)
    }

    public var count: Int {
        storage.count
    }

    public mutating func get(_ key: TranslationCacheKey) -> String? {
        guard let value = storage[key] else {
            return nil
        }
        touch(key)
        return value
    }

    public mutating func set(_ value: String, for key: TranslationCacheKey) {
        storage[key] = value
        touch(key)
        while lruOrder.count > capacity {
            let oldest = lruOrder.removeFirst()
            storage.removeValue(forKey: oldest)
        }
    }

    public mutating func clear() {
        storage.removeAll()
        lruOrder.removeAll()
    }

    private mutating func touch(_ key: TranslationCacheKey) {
        if let index = lruOrder.firstIndex(of: key) {
            lruOrder.remove(at: index)
        }
        lruOrder.append(key)
    }
}
