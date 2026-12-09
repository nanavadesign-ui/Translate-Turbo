import AppKit
import Carbon.HIToolbox
import OSLog

private let clipboardLog = Logger(subsystem: "com.translateturbo.app", category: "selection")

/// Marks keyboard events that Translate Turbo itself posts, so its own hotkey detector can ignore them.
enum SyntheticEvent {
    static let marker: Int64 = 0x5454_4350 // "TTCP"
}

/// Full copy of the general pasteboard, so it can be put back exactly as it was.
struct PasteboardSnapshot {
    private let items: [[(type: NSPasteboard.PasteboardType, data: Data)]]

    /// Above this size the snapshot is not taken (copying big images around on every click is not worth it).
    static let maxBytes = 16 * 1024 * 1024

    @MainActor
    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot? {
        var total = 0
        var captured: [[(type: NSPasteboard.PasteboardType, data: Data)]] = []

        for item in pasteboard.pasteboardItems ?? [] {
            var entries: [(type: NSPasteboard.PasteboardType, data: Data)] = []
            for type in item.types {
                guard let data = item.data(forType: type) else { continue }
                total += data.count
                if total > maxBytes { return nil }
                entries.append((type: type, data: data))
            }
            captured.append(entries)
        }
        return PasteboardSnapshot(items: captured)
    }

    @MainActor
    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }

        let restored = items.map { entries -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for entry in entries {
                item.setData(entry.data, forType: entry.type)
            }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}

/// Reads the current selection of the frontmost app by sending ⌘C, then puts the clipboard back.
/// Used only for apps that do not expose their selection to Accessibility (see `SelectionFallbackPolicy`).
@MainActor
enum SelectionClipboardReader {
    /// Returns the selected text, or `nil` if the app copied nothing (no selection) or the clipboard is too big to restore safely.
    /// Runs to completion even if the calling task is cancelled, so the clipboard is never left modified.
    static func copySelectedText() async -> String? {
        await Task { @MainActor in
            await perform()
        }.value
    }

    private static func perform() async -> String? {
        let pasteboard = NSPasteboard.general

        guard let snapshot = PasteboardSnapshot.capture(from: pasteboard) else {
            clipboardLog.notice("copy fallback skipped: clipboard too large to restore")
            return nil
        }

        let baseline = pasteboard.changeCount
        postSyntheticCopy()

        // Browsers answer ⌘C within a few milliseconds; give slow pages up to ~280 ms.
        var changed = false
        for _ in 0..<14 {
            try? await Task.sleep(for: .milliseconds(20))
            if pasteboard.changeCount != baseline {
                changed = true
                break
            }
        }

        guard changed else {
            clipboardLog.notice("copy fallback: nothing was copied (no selection)")
            return nil
        }

        let text = pasteboard.string(forType: .string)
        snapshot.restore(to: pasteboard)
        clipboardLog.notice("copy fallback: copied \(text?.count ?? 0, privacy: .public) chars, clipboard restored")
        return text
    }

    private static func postSyntheticCopy() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false)
        else {
            return
        }
        for event in [keyDown, keyUp] {
            event.flags = .maskCommand
            event.setIntegerValueField(.eventSourceUserData, value: SyntheticEvent.marker)
            event.post(tap: .cghidEventTap)
        }
    }
}
