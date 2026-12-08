import Foundation

public struct TranslationCacheKey: Hashable, Codable, Sendable {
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

public struct TranslationCacheEntry: Codable, Equatable, Sendable {
    public let key: TranslationCacheKey
    public let value: String

    public init(key: TranslationCacheKey, value: String) {
        self.key = key
        self.value = value
    }
}

/// Bounded in-memory LRU cache for instant 0ms repeat and language-toggle translations.
public struct TranslationCache: Sendable {
    public let capacity: Int
    private var storage: [TranslationCacheKey: String] = [:]
    private var lruOrder: [TranslationCacheKey] = []

    public init(capacity: Int = 500) {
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

    public func exportEntries() -> [TranslationCacheEntry] {
        lruOrder.compactMap { key in
            guard let value = storage[key] else { return nil }
            return TranslationCacheEntry(key: key, value: value)
        }
    }

    public mutating func importEntries(_ entries: [TranslationCacheEntry]) {
        storage.removeAll()
        lruOrder.removeAll()
        for entry in entries {
            set(entry.value, for: entry.key)
        }
    }

    private mutating func touch(_ key: TranslationCacheKey) {
        if let index = lruOrder.firstIndex(of: key) {
            lruOrder.remove(at: index)
        }
        lruOrder.append(key)
    }
}

/// Persistent disk store for `TranslationCache` using coalesced background writes.
public final class TranslationCacheDiskStore: @unchecked Sendable {
    public let fileURL: URL
    public let maxEntryCharacterCount: Int
    public let debounceMilliseconds: Int

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.translateturbo.cache-disk", qos: .utility)
    private var pendingWorkItem: DispatchWorkItem?

    public static func defaultStore() -> TranslationCacheDiskStore {
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let url = cachesDir
            .appendingPathComponent("com.translateturbo.app", isDirectory: true)
            .appendingPathComponent("translation-cache-v1.json", isDirectory: false)
        return TranslationCacheDiskStore(fileURL: url)
    }

    public init(
        fileURL: URL,
        maxEntryCharacterCount: Int = 2000,
        debounceMilliseconds: Int = 350
    ) {
        self.fileURL = fileURL
        self.maxEntryCharacterCount = max(1, maxEntryCharacterCount)
        self.debounceMilliseconds = max(0, debounceMilliseconds)
    }

    public func load() -> [TranslationCacheEntry] {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([TranslationCacheEntry].self, from: data) else {
            return []
        }
        return decoded
    }

    public func scheduleSave(_ entries: [TranslationCacheEntry]) {
        let filtered = filteredEntries(entries)
        let targetURL = self.fileURL

        lock.lock()
        pendingWorkItem?.cancel()
        let workItem = DispatchWorkItem {
            Self.writeToDisk(filtered, fileURL: targetURL)
        }
        pendingWorkItem = workItem
        lock.unlock()

        if debounceMilliseconds == 0 {
            queue.async(execute: workItem)
        } else {
            queue.asyncAfter(deadline: .now() + .milliseconds(debounceMilliseconds), execute: workItem)
        }
    }

    public func flush(_ entries: [TranslationCacheEntry]) {
        let filtered = filteredEntries(entries)
        lock.lock()
        pendingWorkItem?.cancel()
        pendingWorkItem = nil
        lock.unlock()

        Self.writeToDisk(filtered, fileURL: fileURL)
    }

    private func filteredEntries(_ entries: [TranslationCacheEntry]) -> [TranslationCacheEntry] {
        let limit = maxEntryCharacterCount
        return entries.filter {
            $0.key.text.count <= limit && $0.value.count <= limit
        }
    }

    private static func writeToDisk(_ entries: [TranslationCacheEntry], fileURL: URL) {
        do {
            let parent = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(entries)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // Non-fatal cache write error
        }
    }
}
