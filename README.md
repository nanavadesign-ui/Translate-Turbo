<div align="center">

<img src="docs/assets/app-icon.png" alt="Translate Turbo Icon" width="112" />

<br />
<br />

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/brand-horizontal-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/brand-horizontal-light.svg" />
  <img src="docs/assets/brand-horizontal-light.svg" alt="Translator Turbo" height="44" />
</picture>

# Translate Turbo

**An ultra-lightweight, native macOS offline translator powered by Apple Translation — triggered instantly with double `⌘C + ⌘C`.**

![macOS 26+](https://img.shields.io/badge/macOS-26.0%2B-0A84FF?style=flat-square&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple_Silicon-M1%2FM2%2FM3%2FM4-1D1D1F?style=flat-square)
![100% Offline](https://img.shields.io/badge/Offline-Apple_Translation-34C759?style=flat-square)
![Swift 6.2](https://img.shields.io/badge/Stack-Swift_6.2_%2B_SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)

<br />

<a href="https://github.com/nanavadesign-ui/Translate-Turbo/releases/latest/download/Translate-Turbo-macOS.dmg">
  <img src="https://img.shields.io/badge/Download_for_macOS-Translate_Turbo_(.dmg)-6C3BFF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Translate Turbo for macOS (.dmg)" />
</a>

<br />
<sub>Vector SVG mark (<a href="assets/logo.svg">assets/logo.svg</a>) • Choose any 20+ supported languages • Zero telemetry</sub>

</div>

---

Built as a fast, distraction-free alternative to heavy Electron translators. Highlight text anywhere on your Mac, press **`⌘C` twice** (or click the small brand icon beside your selection), and an ultra-compact **translation-only card** pops up right next to your text — never covering what you are reading — with instant on-device translation and a tiny native footprint. Press **`⌘B`** to bookmark words into **Word Notes**, **`⌘E`** for the full editor, or **`⌥Space`** anytime.

---

<p align="center">
  <img src="docs/assets/hero-banner.png" alt="Translate Turbo Hero Showcase" width="840" />
</p>

## Screenshots

### Ultra-Compact Quick Card (`⌘C + ⌘C` Near Selected Text)
By default (**Near Text + Compact Card**), double-pressing **`⌘C`** opens a minimal translation-only floating card right beside your highlighted text. Press **`⌘E`** to expand anytime.

<p align="center">
  <img src="docs/screenshots/quick-card.png" alt="Translate Turbo Ultra-Compact Quick Card" width="760" />
</p>

### Dual-Language Mode & Full Split Editor
Configure a second target language (e.g., German + English) to translate into both targets simultaneously, save words with **`⌘B`**, or paste back with **`⌘↵`**.

<p align="center">
  <img src="docs/screenshots/dual-mode.png" alt="Translate Turbo Dual-Language Mode" width="760" />
</p>

### Word Notes & Flashcard Export (`⌘⇧N`)
Bookmark words and phrases straight from the compact card or full editor. Everything stays locally on your Mac, grouped by language pair, searchable, speakable, and exportable as a readable list or **Anki / Quizlet TSV**.

<p align="center">
  <img src="docs/screenshots/word-notes.png" alt="Translate Turbo Word Notes" width="740" />
</p>

### First-Run Setup & Settings
Pick your main language and up to two target languages, grant Accessibility access, download Apple's offline packs, and preview where the quick card appears.

<p align="center">
  <img src="docs/screenshots/onboarding.png" alt="Translate Turbo First-Run Setup Wizard" width="660" />
</p>

<p align="center">
  <img src="docs/screenshots/placement.png" alt="Translate Turbo Visual Placement Options" width="660" />
</p>

<p align="center">
  <img src="docs/screenshots/settings.png" alt="Translate Turbo Settings" width="660" />
</p>

---

## Key Features

- **Ultra-Compact Quick Card & Full Editor**
  - **Near Text + Text-Adaptive Sizing (`⌘C + ⌘C`)**: Uses macOS Accessibility text bounds and live SwiftUI geometry tracking to appear beside your selection (`below`, `above`, or `beside` tall selections) with zero overlap, stretching smoothly from 2 words to long paragraphs.
  - **Expand & Collapse Anytime (`⌘E`)**: Toggle seamlessly between the minimalist translation-only card and the full split editor with language switchers, dual targets, swap, clipboard Paste, and paste-back (`⌘↵`).
  - **Refined Native Craft**: Frosted material surface with luminous specular hairline border, tactile hover icon pills with subtle count badges, high-contrast dual-mode segments in both Light & Dark mode, and clean keycap shortcut footers.
- **Word Notes & Flashcards (`⌘B` / `⌘⇧N`)**
  - Save any translation from either the quick card or the full window with **`⌘B`**.
  - Grouped by language pair, instant search (`⌘F`), multi-select delete (`⌫`) with undo (`⌘Z`), double-click to reopen in the translator, speech playback, and export to **Readable List (`.txt`)** or **Anki / Quizlet Flashcards (`.tsv`)**.
  - Persisted atomically in `~/Library/Application Support/com.translateturbo.app/word-notes-v1.json`.
- **One-Handed Selection Icon**
  - Select text with the mouse and a tiny brand icon appears right beside your pointer. Click it to translate without touching the clipboard or stealing focus. Password fields are ignored.
  - Toggle off anytime in Settings → **Show translate icon next to selected text**.
- **20+ Languages with Custom Vector Flags**
  - Bespoke CoreGraphics vector flags (`LanguageFlagIcon`) across menus, segmented controls, Word Notes, and History — zero OS emoji flags.
  - Regional variants collapse cleanly to base languages; Chinese preserves script distinction (`zh-Hans` / `zh-Hant`).
- **Always-Ready Background Service**
  - Optional LaunchAgent (`~/Library/LaunchAgents/com.translateturbo.agent.plist`) starts silently at login. Closing windows or pressing `⌘Q` hides cleanly to the background; exit completely with **`⌥⌘Q`** or Menu Bar → **Quit Completely**.
  - `SIGTERM` flushes notes, history, and translation cache atomically before exit.
- **Fast, Tiny & 100% Offline**
  - Pure Swift 6.2 + AppKit + SwiftUI compiled with `-Osize` and stripped symbols (~`1.3 MB` binary, zero Electron runtime).
  - On-device Apple `Translation` framework with background pair pre-warming, parallel availability checks, adaptive capture polling (`3–22 ms`), 42 ms Smart Wait + 120 Hz spring animations, and a persistent 500-item LRU cache for instant `0 ms` repeats.
  - Built-in offline speech (`AVSpeechSynthesizer`), paste-back (`⌘↵`), and 30-item recent history.

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| **`⌘C + ⌘C`** | Open compact translation card near selected text |
| **Select text → click icon** | Same card, one-handed, without touching the clipboard |
| **`⌥Space`** | Open full translator window |
| **`⌘E`** | Expand compact card / collapse back to mini card |
| **`⌘B`** | Save or remove current translation from Word Notes |
| **`⌘⇧N`** | Open Word Notes |
| **`Tab`** | Cycle target language |
| **`⌘D`** | Toggle Dual-Language mode |
| **`⌘S`** | Swap source and target languages |
| **`↵` (Enter)** | Copy translation and close panel |
| **`⌘↵`** | Copy translation and paste it back into the previous app |
| **`⌘1` / `⌘2`** | Copy 1st or 2nd card in Dual-Language mode |
| **`⌘,`** | Open Settings |
| **`⌘W` / `Esc`** | Close current window or return from Word Notes |
| **`⌘Q`** | Hide to background (keeps `⌘C + ⌘C` active) |
| **`⌥⌘Q`** | Quit Translate Turbo completely |

---

## Installation

### Direct Download (`.dmg`)

1. Download **[Translate-Turbo-macOS.dmg](https://github.com/nanavadesign-ui/Translate-Turbo/releases/latest/download/Translate-Turbo-macOS.dmg)**.
2. Open the `.dmg` and drag **Translate Turbo.app** into **Applications**.
3. Launch **Translate Turbo** and follow the 3-step welcome wizard.
   > **Unsigned / ad-hoc builds:** On first launch, right-click **Translate Turbo.app → Open**, or allow it in *System Settings → Privacy & Security → Open Anyway*.

### Build from Source

Requires **macOS 26.0+** and **Xcode / Swift 6.2+**:

```zsh
git clone https://github.com/nanavadesign-ui/Translate-Turbo.git
cd Translate-Turbo
./scripts/build-app.sh --install
```

`--install` gracefully stops any running instance (flushing notes/history/cache via `SIGTERM`), re-signs with your `Apple Development` certificate if available (or `CODESIGN_IDENTITY=<name>`) so Accessibility permission persists across updates, and restarts the background LaunchAgent cleanly.

Run unit tests:

```zsh
swift test
```

Package a styled drag-and-drop `.dmg` locally (output to gitignored `releases/Translate-Turbo-macOS.dmg`):

```zsh
./scripts/package-dmg.sh
```

---

## Project Structure

```text
assets/
├── logo.svg                  # Brand vector mark (Ultraviolet + Pink + Spark)
├── about-hero.jpg            # Artwork embedded in About window
├── dmg-background.png        # Styled Finder background for DMG installer
└── brand/                    # Kept icon, menu bar template & light/dark lockups
Sources/
├── TranslaterTurboCore/      # Language profile, detector, router, placement, cache, history, Word Notes, Apple Translation
└── TranslaterTurbo/          # SwiftUI/AppKit app: compact card, editor, Word Notes, onboarding, Settings, About, LaunchAgent
Tests/
└── TranslaterTurboCoreTests/ # XCTest unit test suite
scripts/
├── generate-icon.swift       # AppIcon.icns & menu bar template icon generator
├── build-app.sh              # Size-optimized release bundler, codesign & safe reinstall
└── package-dmg.sh            # Styled drag-and-drop macOS .dmg packager
docs/
├── assets/                   # Hero banner, app icon PNG & SVG lockups
└── screenshots/              # Rendered Retina screenshots
```

---

## License

MIT License — see [LICENSE](LICENSE).
