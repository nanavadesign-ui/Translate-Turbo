import Foundation
import Observation

/// A single saved word or phrase with its translation into one target language.
/// Dual-mode translations are saved as two notes, one per language pair, so every
/// note belongs to exactly one language group.
public struct WordNote: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var savedAt: Date
    public let sourceText: String
    public let sourceLanguage: AppLanguage
    public let targetLanguage: AppLanguage
    public var translation: String

    public init(
        id: UUID = UUID(),
        savedAt: Date = Date(),
        sourceText: String,
        sourceLanguage: AppLanguage,
        targetLanguage: AppLanguage,
        translation: String
    ) {
        self.id = id
        self.savedAt = savedAt
        self.sourceText = sourceText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.translation = translation
    }

    public var pair: LanguagePair {
        LanguagePair(source: sourceLanguage, target: targetLanguage)
    }

    /// Identity used for de-duplication: the same text in the same language pair is one note,
    /// regardless of letter case or surrounding whitespace.
    var dedupKey: String {
        WordNote.dedupKey(sourceText: sourceText, source: sourceLanguage, target: targetLanguage)
    }

    static func dedupKey(sourceText: String, source: AppLanguage, target: AppLanguage) -> String {
        let normalized = sourceText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        return "\(source.code)->\(target.code)|\(normalized)"
    }
}

/// Notes of one language pair, newest first.
public struct WordNoteGroup: Identifiable, Equatable, Sendable {
    public let pair: LanguagePair
    public let notes: [WordNote]

    public var id: String { pair.id }

    public init(pair: LanguagePair, notes: [WordNote]) {
        self.pair = pair
        self.notes = notes
    }

    public var title: String {
        "\(pair.source.displayName) → \(pair.target.displayName)"
    }
}

public enum WordNotesExportFormat: String, CaseIterable, Identifiable, Sendable {
    /// Human-readable list with a heading per language pair.
    case readableList
    /// One `word<TAB>translation` line per note, importable into Anki, Quizlet and spreadsheets.
    case tabSeparated

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .readableList: return "Readable List"
        case .tabSeparated: return "Flashcards (Anki, Quizlet)"
        }
    }

    public var fileSuffix: String {
        switch self {
        case .readableList: return "txt"
        case .tabSeparated: return "tsv"
        }
    }
}

public enum WordNotesExporter {
    public static func export(
        _ groups: [WordNoteGroup],
        format: WordNotesExportFormat,
        exportedAt: Date = Date()
    ) -> String {
        switch format {
        case .readableList:
            return readableList(groups, exportedAt: exportedAt)
        case .tabSeparated:
            return tabSeparated(groups)
        }
    }

    private static func readableList(_ groups: [WordNoteGroup], exportedAt: Date) -> String {
        let total = groups.reduce(0) { $0 + $1.notes.count }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var lines: [String] = [
            "Translate Turbo — Word Notes",
            "\(total) \(total == 1 ? "word" : "words") · exported \(dateFormatter.string(from: exportedAt))"
        ]

        for group in groups where !group.notes.isEmpty {
            lines.append("")
            lines.append("\(group.title) (\(group.notes.count))")
            lines.append(String(repeating: "-", count: 40))
            for note in group.notes {
                lines.append("\(singleLine(note.sourceText)) — \(singleLine(note.translation))")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func tabSeparated(_ groups: [WordNoteGroup]) -> String {
        var lines: [String] = []
        for group in groups {
            for note in group.notes {
                let tag = "\(note.sourceLanguage.shortBadge)-\(note.targetLanguage.shortBadge)"
                lines.append("\(tsvField(note.sourceText))\t\(tsvField(note.translation))\t\(tag)")
            }
        }
        return lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
    }

    /// Keeps one note on one line: line breaks become " / ".
    private static func singleLine(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    private static func tsvField(_ text: String) -> String {
        singleLine(text).replacingOccurrences(of: "\t", with: " ")
    }
}

/// Persistent, unlimited store of words the user saved while translating.
/// Stored as JSON in Application Support (not UserDefaults) because it grows without bound
/// and is the user's own data.
@MainActor
@Observable
public final class WordNotesStore {
    public private(set) var notes: [WordNote] = []

    public let fileURL: URL
    private var saveTask: Task<Void, Never>?

    public static func defaultFileURL() -> URL {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return supportDir
            .appendingPathComponent("com.translateturbo.app", isDirectory: true)
            .appendingPathComponent("word-notes-v1.json", isDirectory: false)
    }

    public init(fileURL: URL = WordNotesStore.defaultFileURL()) {
        self.fileURL = fileURL
        load()
    }

    // MARK: Queries

    public func contains(sourceText: String, source: AppLanguage, target: AppLanguage) -> Bool {
        let key = WordNote.dedupKey(sourceText: sourceText, source: source, target: target)
        return notes.contains { $0.dedupKey == key }
    }

    /// Language groups, largest first; ties broken by the most recently saved word.
    public func groups(matching query: String = "") -> [WordNoteGroup] {
        let filtered = filter(notes, query: query)
        let byPair = Dictionary(grouping: filtered, by: \.pair)
        return byPair
            .map { pair, notes in
                WordNoteGroup(pair: pair, notes: notes.sorted { $0.savedAt > $1.savedAt })
            }
            .sorted { lhs, rhs in
                if lhs.notes.count != rhs.notes.count {
                    return lhs.notes.count > rhs.notes.count
                }
                return (lhs.notes.first?.savedAt ?? .distantPast) > (rhs.notes.first?.savedAt ?? .distantPast)
            }
    }

    // MARK: Mutations

    /// Saves a note, or refreshes the existing one for the same text and language pair.
    /// Returns `false` when there is nothing to save.
    @discardableResult
    public func save(
        sourceText: String,
        sourceLanguage: AppLanguage,
        targetLanguage: AppLanguage,
        translation: String,
        at date: Date = Date()
    ) -> Bool {
        let source = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let translated = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty, !translated.isEmpty else { return false }

        let key = WordNote.dedupKey(sourceText: source, source: sourceLanguage, target: targetLanguage)
        if let index = notes.firstIndex(where: { $0.dedupKey == key }) {
            var existing = notes.remove(at: index)
            existing.translation = translated
            existing.savedAt = date
            notes.insert(existing, at: 0)
        } else {
            notes.insert(
                WordNote(
                    savedAt: date,
                    sourceText: source,
                    sourceLanguage: sourceLanguage,
                    targetLanguage: targetLanguage,
                    translation: translated
                ),
                at: 0
            )
        }
        scheduleSave()
        return true
    }

    public func remove(sourceText: String, source: AppLanguage, target: AppLanguage) {
        let key = WordNote.dedupKey(sourceText: sourceText, source: source, target: target)
        notes.removeAll { $0.dedupKey == key }
        scheduleSave()
    }

    public func remove(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        notes.removeAll { ids.contains($0.id) }
        scheduleSave()
    }

    /// Restores notes removed a moment ago (undo).
    public func restore(_ restored: [WordNote]) {
        let existingKeys = Set(notes.map(\.dedupKey))
        let missing = restored.filter { !existingKeys.contains($0.dedupKey) }
        guard !missing.isEmpty else { return }
        notes = (notes + missing).sorted { $0.savedAt > $1.savedAt }
        scheduleSave()
    }

    // MARK: Persistence

    public func flush() {
        saveTask?.cancel()
        saveTask = nil
        Self.write(notes, to: fileURL)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            notes = []
            return
        }
        do {
            notes = try Self.decoder.decode([WordNote].self, from: data)
                .sorted { $0.savedAt > $1.savedAt }
        } catch {
            // Never overwrite a file we could not read: keep a copy before starting empty.
            let backup = fileURL.deletingPathExtension()
                .appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            notes = []
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        let snapshot = notes
        let url = fileURL
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await Task.detached(priority: .utility) {
                WordNotesStore.write(snapshot, to: url)
            }.value
            self?.saveTask = nil
        }
    }

    nonisolated private static func write(_ notes: [WordNote], to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(notes) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: url, options: .atomic)
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func filter(_ notes: [WordNote], query: String) -> [WordNote] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return notes }
        return notes.filter {
            $0.sourceText.localizedCaseInsensitiveContains(trimmed) ||
            $0.translation.localizedCaseInsensitiveContains(trimmed)
        }
    }
}
