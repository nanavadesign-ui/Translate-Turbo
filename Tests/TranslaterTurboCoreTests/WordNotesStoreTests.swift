import Foundation
import Testing
@testable import TranslaterTurboCore

@MainActor
struct WordNotesStoreTests {
    private func makeStore() -> WordNotesStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("word-notes-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("notes.json")
        return WordNotesStore(fileURL: url)
    }

    @Test func savesAndDeduplicatesCaseInsensitively() {
        let store = makeStore()
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        store.save(sourceText: "  haus ", sourceLanguage: .german, targetLanguage: .russian, translation: "здание")

        #expect(store.notes.count == 1)
        #expect(store.notes.first?.translation == "здание")
        #expect(store.contains(sourceText: "HAUS", source: .german, target: .russian))
    }

    @Test func sameWordInAnotherPairIsSeparateNote() {
        let store = makeStore()
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .english, translation: "house")
        #expect(store.notes.count == 2)
        #expect(!store.contains(sourceText: "Haus", source: .german, target: .spanish))
    }

    @Test func ignoresEmptyInput() {
        let store = makeStore()
        #expect(!store.save(sourceText: "  ", sourceLanguage: .german, targetLanguage: .russian, translation: "дом"))
        #expect(!store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: ""))
        #expect(store.notes.isEmpty)
    }

    @Test func groupsByLanguagePairLargestFirst() {
        let store = makeStore()
        let base = Date(timeIntervalSince1970: 1_000)
        store.save(sourceText: "cat", sourceLanguage: .english, targetLanguage: .russian, translation: "кошка", at: base)
        store.save(sourceText: "Hund", sourceLanguage: .german, targetLanguage: .russian, translation: "собака", at: base + 1)
        store.save(sourceText: "Baum", sourceLanguage: .german, targetLanguage: .russian, translation: "дерево", at: base + 2)

        let groups = store.groups()
        #expect(groups.map(\.pair) == [
            LanguagePair(source: .german, target: .russian),
            LanguagePair(source: .english, target: .russian)
        ])
        #expect(groups[0].notes.map(\.sourceText) == ["Baum", "Hund"])
    }

    @Test func searchMatchesSourceAndTranslation() {
        let store = makeStore()
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        store.save(sourceText: "Baum", sourceLanguage: .german, targetLanguage: .russian, translation: "дерево")

        #expect(store.groups(matching: "ДОМ").flatMap(\.notes).map(\.sourceText) == ["Haus"])
        #expect(store.groups(matching: "baum").flatMap(\.notes).map(\.sourceText) == ["Baum"])
        #expect(store.groups(matching: "xyz").isEmpty)
    }

    @Test func removeAndRestore() {
        let store = makeStore()
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        let removed = store.notes
        store.remove(ids: Set(removed.map(\.id)))
        #expect(store.notes.isEmpty)
        store.restore(removed)
        #expect(store.notes == removed)
    }

    @Test func persistsAcrossInstances() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("word-notes-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("notes.json")
        let first = WordNotesStore(fileURL: url)
        first.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        first.flush()

        let second = WordNotesStore(fileURL: url)
        #expect(second.notes.map(\.translation) == ["дом"])
    }

    @Test func unreadableFileIsBackedUpNotLost() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("word-notes-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("notes.json")
        try Data("not json".utf8).write(to: url)

        let store = WordNotesStore(fileURL: url)
        #expect(store.notes.isEmpty)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.contains("unreadable") })
    }

    @Test func readableExportHasGroupHeadingsAndOneLinePerWord() {
        let store = makeStore()
        store.save(sourceText: "Haus", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")
        store.save(sourceText: "good\nmorning", sourceLanguage: .english, targetLanguage: .russian, translation: "доброе утро")

        let text = WordNotesExporter.export(
            store.groups(),
            format: .readableList,
            exportedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(text.contains("2 words · exported 1970-01-01"))
        #expect(text.contains("German → Russian (1)"))
        #expect(text.contains("Haus — дом"))
        #expect(text.contains("good / morning — доброе утро"))
    }

    @Test func tabSeparatedExportIsFlashcardReady() {
        let store = makeStore()
        store.save(sourceText: "Haus\tfoo", sourceLanguage: .german, targetLanguage: .russian, translation: "дом")

        let text = WordNotesExporter.export(store.groups(), format: .tabSeparated)
        #expect(text == "Haus foo\tдом\tDE-RU\n")
    }
}
