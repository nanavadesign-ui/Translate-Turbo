import Foundation
import Observation

public struct TranslationHistoryItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let sourceText: String
    public let sourceLanguage: AppLanguage
    public let primaryTarget: AppLanguage
    public let primaryTranslation: String
    public let secondaryTarget: AppLanguage?
    public let secondaryTranslation: String?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        sourceText: String,
        sourceLanguage: AppLanguage,
        primaryTarget: AppLanguage,
        primaryTranslation: String,
        secondaryTarget: AppLanguage? = nil,
        secondaryTranslation: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.sourceText = sourceText
        self.sourceLanguage = sourceLanguage
        self.primaryTarget = primaryTarget
        self.primaryTranslation = primaryTranslation
        self.secondaryTarget = secondaryTarget
        self.secondaryTranslation = secondaryTranslation
    }
}

@MainActor
@Observable
public final class TranslationHistoryStore {
    public private(set) var items: [TranslationHistoryItem] = []

    private let defaults: UserDefaults
    private let storageKey: String
    private let maxItems: Int

    public init(
        defaults: UserDefaults = .standard,
        storageKey: String = "TranslaterTurbo.history.v1",
        maxItems: Int = 30
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.maxItems = max(1, maxItems)
        load()
    }

    public func add(
        sourceText: String,
        sourceLanguage: AppLanguage,
        primaryTarget: AppLanguage,
        primaryTranslation: String,
        secondaryTarget: AppLanguage? = nil,
        secondaryTranslation: String? = nil
    ) {
        let trimmedSource = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrimary = primaryTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSource.isEmpty, !trimmedPrimary.isEmpty else { return }

        let newItem = TranslationHistoryItem(
            sourceText: trimmedSource,
            sourceLanguage: sourceLanguage,
            primaryTarget: primaryTarget,
            primaryTranslation: trimmedPrimary,
            secondaryTarget: secondaryTarget,
            secondaryTranslation: secondaryTranslation?.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        items.removeAll { existing in
            existing.sourceText == newItem.sourceText &&
            existing.sourceLanguage == newItem.sourceLanguage &&
            existing.primaryTarget == newItem.primaryTarget &&
            existing.secondaryTarget == newItem.secondaryTarget
        }

        items.insert(newItem, at: 0)
        if items.count > maxItems {
            items = Array(items.prefix(maxItems))
        }
        save()
    }

    public func remove(id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    public func clear() {
        items.removeAll()
        save()
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([TranslationHistoryItem].self, from: data) else {
            items = []
            return
        }
        items = Array(decoded.prefix(maxItems))
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(items) {
            defaults.set(encoded, forKey: storageKey)
        }
    }
}
