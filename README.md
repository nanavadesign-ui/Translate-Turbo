<div align="center">

<img src="docs/assets/app-icon.png" alt="Translate Turbo Icon" width="112" />

# Translate Turbo

**An ultra-fast, native macOS offline translator powered by Apple Translation — triggered instantly with double `⌘C + ⌘C`.**

![macOS 26+](https://img.shields.io/badge/macOS-26.0%2B-0A84FF?style=flat-square&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple_Silicon-M1%2FM2%2FM3%2FM4-1D1D1F?style=flat-square)
![100% Offline](https://img.shields.io/badge/Engine-Apple_Translation_(Offline)-34C759?style=flat-square)
![Swift 6](https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)

<br />

<a href="https://github.com/nanavadesign-ui/Translate-Turbo/releases/download/v1.0.0/Translate-Turbo-v1.0.0-macOS.dmg">
  <img src="https://img.shields.io/badge/Download_for_macOS-Translate_Turbo_v1.0.0_(.dmg)-1B5BFF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Translate Turbo for macOS (.dmg)" />
</a>

</div>

---

**Any language Apple Translation supports** works out of the box: pick your languages in the picker and download the offline pack once. Russian, German and English additionally get smart routing (see below).

Built as a lightweight, zero-latency alternative to Electron-based translators like DeepL. Highlight text anywhere on your Mac, press **`⌘C` twice**, and get an instant offline translation in a clean Spotlight-style floating window centered on your screen — with a ~1.7 MB native binary and instant LRU caching.

---

## Screenshots

### Instant Dual-Language Mode for Russian (`DE + EN` at Once)
Short Russian words and phrases automatically translate into **German and English simultaneously**, side-by-side, with one-key copy shortcuts (`⌘1` / `⌘2`).

<p align="center">
  <img src="docs/screenshots/dual-mode.png" alt="Translate Turbo Dual Mode (DE + EN)" width="760" />
</p>

### Clean Single-Language Mode (`DE ↔ RU`, `EN ↔ RU`)
German and English inputs (as well as longer Russian texts) open in clean single-target mode so large paragraphs stay readable without clutter. Press `Tab` anytime to flip languages or `⌘D` to toggle dual view.

<p align="center">
  <img src="docs/screenshots/single-mode.png" alt="Translate Turbo Single Mode (DE to RU)" width="760" />
</p>

### Smart Routing & Offline Apple Language Packs
Manage routing preferences, Turbo (`lowLatency`) vs. Accurate (`highFidelity`) translation strategy, and download Apple's offline language packs right inside Settings.

<p align="center">
  <img src="docs/screenshots/settings.png" alt="Translate Turbo Settings and Language Packs" width="640" />
</p>

---

## Key Features

- **Global `⌘C + ⌘C` Trigger Anywhere**
  - First `⌘C` behaves as normal macOS copy.
  - Second `⌘C` within 400 ms (adjustable `250–650 ms`) captures the clipboard and opens the translator **centered on your active screen** (never obscuring text under your cursor).
  - Uses hardware `keyCode` matching (`kVK_ANSI_C`), so `⌘C + ⌘C` works reliably across **Russian (ЙЦУКЕН), German (QWERTZ), and English (QWERTY)** keyboard layouts.
- **Smart `DE ↔ RU` & `EN ↔ RU` Routing**
  - **German** → automatically translates to **Russian**.
  - **English** → automatically translates to **Russian**.
  - **Russian** → automatically shows **both German (`DE`) and English (`EN`)** for short phrases (configurable threshold, default `≤ 120` chars), and switches to single-language mode (`DE` or `EN`) for longer texts.
  - Supports all other languages installed in Apple Translation via the language picker.
- **Built for Speed**
  - Native Swift 6 + AppKit + SwiftUI (`~1.7 MB` executable, zero Electron overhead).
  - Powered by Apple's on-device `Translation` framework with pre-warmed `TranslationSession` instances and `.lowLatency` strategy on macOS 26.4+.
  - In-memory LRU cache (200 entries) makes repeated translations and `Tab` language switches return in **0 ms**.
- **Extras Included**
  - Instant offline text-to-speech pronunciation (`AVSpeechSynthesizer`) for source and translated text.
  - One-key paste-back (`⌘↵`) to replace selected text directly inside the previous app.
  - Recent 30 translations saved locally in the menu bar & Settings history.

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| **`⌘C + ⌘C`** | Translate selected text from any app |
| **`⌥Space`** | Open empty translator window manually |
| **`Tab`** | Switch target language (`DE ↔ EN` / `RU ↔ EN` / `RU ↔ DE`) |
| **`⌘D`** | Toggle Dual-Language mode (`DE + EN`) |
| **`⌘S`** | Swap source and target languages |
| **`↵` (Enter)** | Copy translation and close window |
| **`⌘↵`** | Copy translation and paste it back into the previous app |
| **`⌘1` / `⌘2`** | Copy 1st or 2nd card in Dual-Language mode |
| **`⌘,`** | Open Settings |
| **`Esc`** | Close floating window |

---

## Installation

### Option 1: Direct Download (No Terminal Required)

1. Download **[Translate-Turbo-v1.0.0-macOS.dmg](https://github.com/nanavadesign-ui/Translate-Turbo/releases/download/v1.0.0/Translate-Turbo-v1.0.0-macOS.dmg)**.
2. Double-click the `.dmg` file and drag **Translate Turbo.app** into your **Applications** folder.
3. Launch **Translate Turbo** from Applications.
   > **Note on ad-hoc signed builds:** Because this app is signed locally without a paid Apple Developer notarization certificate, macOS Gatekeeper may ask for confirmation on first launch. Right-click **Translate Turbo.app → Open**, or go to *System Settings → Privacy & Security → Open Anyway*.

### Option 2: Build from Source

Requires **macOS 26.0+** and **Xcode / Swift 6.2+**:

```zsh
git clone https://github.com/nanavadesign-ui/Translate-Turbo.git
cd Translate-Turbo
./scripts/build-app.sh --install
```

Run the unit test suite:

```zsh
swift test
```

---

## First-Run Setup

1. **Grant Accessibility Permission (once)**
   To detect global `⌘C + ⌘C` across all apps, click **Enable** in the banner (or the menu bar icon) and allow **Translate Turbo** in *System Settings → Privacy & Security → Accessibility*.
2. **Download Offline Apple Language Packs**
   If a language pair isn't cached by macOS yet, click **Download Now** in the translator banner or open *Settings (`⌘,`) → Languages & Packs* and download `DE ↔ RU` and `EN ↔ RU` once. After that, everything runs 100% offline.

---

## Project Structure

```text
Sources/
├── TranslaterTurboCore/      # Language detection, routing, LRU cache, history, double-tap detector, Apple Translation engine
└── TranslaterTurbo/          # macOS app: menu bar, centered NSPanel, CGEventTap monitor, SwiftUI views, speech, screenshots
Tests/
└── TranslaterTurboCoreTests/ # XCTest unit test suite (25 tests)
scripts/
├── generate-icon.swift       # Programmatic AppIcon.icns & PNG icon generator
├── build-app.sh              # Release .app bundler and codesign script
└── package-dmg.sh            # Drag-and-drop macOS .dmg installer creator
docs/
├── assets/                   # App icon PNG
└── screenshots/              # Rendered Retina screenshots
```

---

## License

MIT License — see [LICENSE](LICENSE).
