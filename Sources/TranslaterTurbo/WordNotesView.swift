import AppKit
import SwiftUI
import UniformTypeIdentifiers
import TranslaterTurboCore

/// Bookmark toggle shown next to a translation: saves it to Word Notes (⌘B) or removes it.
struct SaveToNotesButton: View {
    @Bindable var viewModel: TranslatorViewModel
    let iconSize: CGFloat
    let frameSize: CGFloat

    var body: some View {
        let isSaved = viewModel.isCurrentSavedToNotes
        PanelIconButton(
            systemName: isSaved ? "bookmark.fill" : "bookmark",
            iconSize: iconSize,
            frameSize: frameSize,
            isActive: isSaved,
            isDisabled: !viewModel.canSaveCurrentToNotes,
            accessibilityLabel: isSaved ? "Remove from Word Notes" : "Save to Word Notes",
            helpText: isSaved ? "Remove from Word Notes (⌘B)" : "Save to Word Notes (⌘B)"
        ) {
            viewModel.toggleSaveCurrentToNotes()
        }
    }
}

/// Word Notes shown inside the translator panel itself: same chrome, same material,
/// with a back button to the translator instead of a separate window.
struct WordNotesPanelView: View {
    @Bindable var store: WordNotesStore
    let speechService: SpeechService
    @Bindable var focusState: PanelFocusState

    var isStaticPreview: Bool = false
    let onBack: () -> Void
    var onOpenNote: (WordNote) -> Void = { _ in }
    let onClose: () -> Void
    /// Saves exported text through a save sheet attached to the panel.
    let onExport: (_ text: String, _ suggestedName: String, _ contentType: UTType) -> Void

    @State private var scope: LanguagePair?
    @State private var query = ""
    @State private var selection = Set<UUID>()
    @State private var hoveredID: UUID?
    @State private var lastDeleted: [WordNote] = []
    @State private var toast: String?
    @State private var toastIcon: String = "checkmark.circle.fill"
    @State private var toastTask: Task<Void, Never>?
    @FocusState private var isSearchFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let allGroups = store.groups()
        let filteredGroups = query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? allGroups
            : store.groups(matching: query)
        let groups = visibleGroups(from: filteredGroups)

        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                header(groups: groups)
                Divider().opacity(0.42)

                if !store.notes.isEmpty {
                    filterBar(allGroups: allGroups)
                    Divider().opacity(0.35)
                }

                content(groups: groups)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider().opacity(0.42)
                footer(allGroups: allGroups)
            }

            if let toast {
                ToastPill(message: toast, systemImage: toastIcon)
                    .padding(.trailing, 18)
                    .padding(.bottom, 42)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.16), value: toast)
        .frame(minWidth: 420, minHeight: 360)
        // Same luminous surface as the translator, so switching reads as one unified panel.
        .turboPanelSurface(isStaticPreview: isStaticPreview, cornerRadius: 14)
        .tint(BrandTheme.accent(for: colorScheme))
        .onChange(of: store.notes.count) { _, _ in
            if let scope, !store.notes.contains(where: { $0.pair == scope }) {
                self.scope = nil
            }
        }
        .onChange(of: focusState.notesSearchNonce) { _, _ in
            isSearchFocused = true
        }
        .onChange(of: focusState.notesUndoNonce) { _, _ in
            undoDelete()
        }
        .onChange(of: focusState.notesDeleteNonce) { _, _ in
            delete(ids: selection)
        }
    }

    // MARK: - Header (mirrors the translator header)

    private func header(groups: [WordNoteGroup]) -> some View {
        HStack(spacing: 9) {
            BrandMarkView(size: 17)

            Button {
                onBack()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("Translator")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(BrandTheme.hairline, lineWidth: 0.75)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileScaleButtonStyle())
            .help("Back to translator (Esc)")

            HStack(spacing: 6) {
                Text("Word Notes")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if !store.notes.isEmpty {
                    Text("\(store.notes.count)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(BrandTheme.accentText(for: colorScheme))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(BrandTheme.accentSoft(for: colorScheme), in: Capsule())
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 4) {
                exportMenu(groups: groups)
                PanelVerticalDivider(height: 14)
                PanelIconButton(
                    systemName: "xmark",
                    iconSize: 10.5,
                    frameSize: 24,
                    weight: .semibold,
                    accessibilityLabel: "Close",
                    helpText: "Close (⌘W)"
                ) {
                    onClose()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background {
            if !isStaticPreview {
                WindowDragHandle()
            }
        }
    }

    // MARK: - Filter bar: language chips + search

    private func filterBar(allGroups: [WordNoteGroup]) -> some View {
        let chips = HStack(spacing: 6) {
            chip(title: "All", count: store.notes.count, language: nil, isSelected: scope == nil) {
                scope = nil
            }
            ForEach(allGroups) { group in
                chip(
                    title: "\(group.pair.source.shortBadge) → \(group.pair.target.shortBadge)",
                    count: group.notes.count,
                    language: group.pair.source,
                    isSelected: scope == group.pair
                ) {
                    scope = (scope == group.pair) ? nil : group.pair
                }
                .help(group.title)
            }
        }

        return HStack(spacing: 10) {
            if isStaticPreview {
                chips
                Spacer(minLength: 0)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    chips
                }
            }

            searchField
                .frame(width: 168)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func chip(
        title: String,
        count: Int,
        language: AppLanguage?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let language {
                    LanguageFlagIcon(language: language, width: 15, height: 11)
                }
                Text(title)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? BrandTheme.accentText(for: colorScheme).opacity(0.8) : Color.secondary)
            }
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 9)
            .frame(height: 24)
            .foregroundStyle(isSelected ? BrandTheme.accentText(for: colorScheme) : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .fill(isSelected ? BrandTheme.accentSoft(for: colorScheme) : BrandTheme.subtleFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .strokeBorder(isSelected ? BrandTheme.accentBorder(for: colorScheme) : BrandTheme.hairline, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileScaleButtonStyle())
    }

    private var searchField: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            if isStaticPreview {
                Text("Search")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField("Search", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($isSearchFocused)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 6.5, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                .strokeBorder(isSearchFocused ? BrandTheme.accentBorder(for: colorScheme) : BrandTheme.hairline, lineWidth: isSearchFocused ? 1 : 0.75)
        )
    }

    // MARK: - Content

    private func visibleGroups(from groups: [WordNoteGroup]) -> [WordNoteGroup] {
        guard let scope else { return groups }
        return groups.filter { $0.pair == scope }
    }

    @ViewBuilder
    private func content(groups: [WordNoteGroup]) -> some View {
        if store.notes.isEmpty {
            VStack(spacing: 14) {
                emptyState(
                    icon: "bookmark",
                    title: "No saved words yet",
                    message: "Translate a word, then press ⌘B or click the bookmark. Everything you save is grouped by language pair here."
                )
                Button("Back to Translator") {
                    onBack()
                }
                .buttonStyle(TurboPrimaryButtonStyle(cornerRadius: 7, horizontalPadding: 14, verticalPadding: 6))
                .font(.system(size: 12, weight: .semibold))
            }
        } else if groups.isEmpty {
            VStack(spacing: 12) {
                emptyState(icon: "magnifyingglass", title: "Nothing matches “\(query)”", message: "Try another spelling or search across all languages.")
                Button("Clear Search") {
                    query = ""
                    scope = nil
                }
                .controlSize(.small)
            }
        } else {
            notesList(groups: groups)
        }
    }

    private func emptyState(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(BrandTheme.accentSoft(for: colorScheme))
                    .frame(width: 48, height: 48)
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(BrandTheme.accentText(for: colorScheme))
            }
            Text(title)
                .font(.system(size: 14.5, weight: .semibold))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private func notesList(groups: [WordNoteGroup]) -> some View {
        let showsHeaders = scope == nil && groups.count > 1
        if isStaticPreview {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { gIdx, group in
                    if showsHeaders {
                        HStack(spacing: 7) {
                            LanguageFlagIcon(language: group.pair.source, width: 14, height: 10)
                            Text(group.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("\(group.notes.count)")
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1)
                                .background(BrandTheme.subtleFill, in: Capsule())
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, gIdx == 0 ? 10 : 14)
                        .padding(.bottom, 4)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(group.notes.enumerated()), id: \.element.id) { idx, note in
                            if idx > 0 {
                                Divider()
                                    .opacity(0.22)
                                    .padding(.horizontal, 18)
                            }
                            noteRow(note)
                                .padding(.horizontal, 10)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
        } else {
            List(selection: $selection) {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.notes) { note in
                            noteRow(note)
                                .tag(note.id)
                                .listRowInsets(EdgeInsets(top: 1, leading: 10, bottom: 1, trailing: 10))
                                .listRowBackground(Color.clear)
                        }
                    } header: {
                        if showsHeaders {
                            HStack(spacing: 7) {
                                LanguageFlagIcon(language: group.pair.source, width: 14, height: 10)
                                Text(group.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("\(group.notes.count)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1)
                                    .background(BrandTheme.subtleFill, in: Capsule())
                            }
                            .padding(.top, 6)
                            .padding(.bottom, 2)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .contextMenu(forSelectionType: UUID.self) { ids in
                if ids.count == 1, let note = store.notes.first(where: { ids.contains($0.id) }) {
                    Button("Open in Translator") { onOpenNote(note) }
                    Divider()
                }
                if !ids.isEmpty {
                    Button(ids.count == 1 ? "Copy" : "Copy \(ids.count) Words") { copy(ids: ids) }
                    Divider()
                    Button(ids.count == 1 ? "Delete" : "Delete \(ids.count) Words", role: .destructive) {
                        delete(ids: ids)
                    }
                }
            }
            .onDeleteCommand {
                delete(ids: selection)
            }
            .onCopyCommand {
                let text = plainText(for: selection)
                return text.isEmpty ? [] : [NSItemProvider(object: text as NSString)]
            }
        }
    }

    private func noteRow(_ note: WordNote) -> some View {
        let isHovered = hoveredID == note.id
        let isSpeaking = speechService.activeTag == "notes-\(note.id)"
        let showActions = isHovered || isSpeaking

        return HStack(alignment: .center, spacing: 12) {
            Text(note.sourceText)
                .font(.system(size: 13.5, weight: .semibold))
                .tracking(-0.1)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .frame(width: 210, alignment: .leading)

            Image(systemName: "arrow.right")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(BrandTheme.accent(for: colorScheme).opacity(0.65))

            Text(note.translation)
                .font(.system(size: 13.5))
                .foregroundStyle(.primary.opacity(0.76))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            ZStack(alignment: .trailing) {
                Text(note.savedAt, format: .dateTime.day().month(.abbreviated))
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .opacity(showActions ? 0 : 1)

                HStack(spacing: 1) {
                    PanelIconButton(
                        systemName: isSpeaking ? "stop.circle.fill" : "speaker.wave.2",
                        iconSize: 10.5,
                        frameSize: 22,
                        isActive: isSpeaking,
                        accessibilityLabel: "Speak word",
                        helpText: isSpeaking ? "Stop speaking" : "Speak word"
                    ) {
                        speechService.toggleSpeak(note.sourceText, language: note.sourceLanguage, tag: "notes-\(note.id)")
                    }
                    PanelIconButton(
                        systemName: "arrow.up.forward",
                        iconSize: 10,
                        frameSize: 22,
                        accessibilityLabel: "Open in Translator",
                        helpText: "Open in Translator"
                    ) {
                        onOpenNote(note)
                    }
                    PanelIconButton(
                        systemName: "doc.on.doc",
                        iconSize: 10,
                        frameSize: 22,
                        accessibilityLabel: "Copy word and translation",
                        helpText: "Copy word and translation"
                    ) {
                        copy(ids: [note.id])
                    }
                    PanelIconButton(
                        systemName: "trash",
                        iconSize: 10,
                        frameSize: 22,
                        activeColor: .red,
                        accessibilityLabel: "Delete note",
                        helpText: "Delete"
                    ) {
                        delete(ids: [note.id])
                    }
                }
                .opacity(showActions ? 1 : 0)
            }
            .frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? BrandTheme.subtleFill : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isHovered ? BrandTheme.hairline : Color.clear, lineWidth: 0.75)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            onOpenNote(note)
        }
        .onHover { inside in
            if inside {
                hoveredID = note.id
            } else if hoveredID == note.id {
                hoveredID = nil
            }
        }
    }

    // MARK: - Footer

    private func footer(allGroups: [WordNoteGroup]) -> some View {
        HStack(spacing: 10) {
            Text(summaryText(allGroups: allGroups))
                .font(.system(size: 11, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                KbdHint(key: "Esc", label: "Back")
                KbdHint(key: "⌘F", label: "Search")
                KbdHint(key: "⌫", label: "Delete")
                KbdHint(key: "⌘Z", label: "Undo")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.02))
    }

    private func summaryText(allGroups: [WordNoteGroup]) -> String {
        let words = store.notes.count
        let languages = allGroups.count
        return "\(words) \(words == 1 ? "word" : "words") · \(languages) \(languages == 1 ? "language pair" : "language pairs")"
    }

    // MARK: - Export

    @ViewBuilder
    private func exportMenu(groups: [WordNoteGroup]) -> some View {
        let count = groups.reduce(0) { $0 + $1.notes.count }
        let scopeLabel = count == store.notes.count ? "All \(count) words" : "\(count) words shown"
        let labelView = HStack(spacing: 4) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 11, weight: .medium))
            Text("Export")
                .font(.system(size: 12, weight: .medium))
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(BrandTheme.subtleFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(BrandTheme.hairline, lineWidth: 0.75)
        )

        if isStaticPreview {
            labelView
                .opacity(count == 0 ? 0.4 : 1)
        } else {
            Menu {
                Section(scopeLabel) {
                    ForEach(WordNotesExportFormat.allCases) { format in
                        Button("Save as \(format.title)…") {
                            onExport(
                                WordNotesExporter.export(groups, format: format),
                                exportFileName(format: format),
                                format == .tabSeparated ? .tabSeparatedText : .plainText
                            )
                        }
                    }
                }
                Divider()
                Button("Copy List") {
                    writeToClipboard(WordNotesExporter.export(groups, format: .readableList))
                    flash("Copied \(count) \(count == 1 ? "word" : "words")")
                }
            } label: {
                labelView
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(count == 0)
            .opacity(count == 0 ? 0.4 : 1)
            .help("Export the words shown as a text file")
        }
    }

    private func exportFileName(format: WordNotesExportFormat) -> String {
        let date = Date().formatted(.iso8601.year().month().day())
        let scopePart = scope.map { "\($0.source.shortBadge)-\($0.target.shortBadge)" } ?? "All"
        return "Word Notes \(scopePart) \(date).\(format.fileSuffix)"
    }

    // MARK: - Actions

    private func plainText(for ids: Set<UUID>) -> String {
        store.notes
            .filter { ids.contains($0.id) }
            .map { "\($0.sourceText) — \($0.translation)" }
            .joined(separator: "\n")
    }

    private func copy(ids: Set<UUID>) {
        let text = plainText(for: ids)
        guard !text.isEmpty else { return }
        writeToClipboard(text)
        flash(ids.count == 1 ? "Copied" : "Copied \(ids.count) words")
    }

    private func writeToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    private func delete(ids: Set<UUID>) {
        let removed = store.notes.filter { ids.contains($0.id) }
        guard !removed.isEmpty else { return }
        store.remove(ids: ids)
        selection.subtract(ids)
        lastDeleted = removed
        flash(
            removed.count == 1 ? "Deleted · ⌘Z to undo" : "Deleted \(removed.count) words · ⌘Z to undo",
            icon: "trash"
        )
    }

    private func undoDelete() {
        guard !lastDeleted.isEmpty else { return }
        store.restore(lastDeleted)
        let count = lastDeleted.count
        lastDeleted = []
        flash(count == 1 ? "Restored" : "Restored \(count) words", icon: "arrow.uturn.backward.circle.fill")
    }

    private func flash(_ message: String, icon: String = "checkmark.circle.fill") {
        toastTask?.cancel()
        toastIcon = icon
        toast = message
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2200))
            guard !Task.isCancelled else { return }
            toast = nil
        }
    }
}
