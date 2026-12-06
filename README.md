<div align="center">

<img src="docs/assets/app-icon.png" alt="Translate Turbo Icon" width="112" />

# Translate Turbo

**An ultra-lightweight, native macOS offline translator powered by Apple Translation — triggered instantly with double `⌘C + ⌘C`.**

![macOS 26+](https://img.shields.io/badge/macOS-26.0%2B-0A84FF?style=flat-square&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple_Silicon-M1%2FM2%2FM3%2FM4-1D1D1F?style=flat-square)
![100% Offline](https://img.shields.io/badge/Engine-Apple_Translation_(Offline)-34C759?style=flat-square)
![Swift 6](https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)

<br />

<a href="https://github.com/nanavadesign-ui/Translate-Turbo/raw/main/releases/Translate-Turbo-macOS.dmg">
  <img src="https://img.shields.io/badge/Download_for_macOS-Translate_Turbo_(.dmg)-1B5BFF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Translate Turbo for macOS (.dmg)" />
</a>

<br />
<sub>Includes <a href="assets/logo.svg">vector SVG brand logo</a> • English default UI • Choose any 20+ supported languages</sub>

</div>

---

Built as a fast, distraction-free alternative to heavy Electron translators. Highlight text anywhere on your Mac, press **`⌘C` twice**, and Translate Turbo glides in neatly **beside your workspace** — never covering the text you are reading — with instant on-device translation and a tiny native footprint.

---

## Screenshots

### Smart Side Panel (Never Covers Your Text)
By default (**Smart Side**), Translate Turbo docks cleanly on the opposite side of the screen from your cursor so your document, browser, or chat stays completely visible while you read the translation.

<p align="center">
  <img src="docs/screenshots/side-panel.png" alt="Translate Turbo Smart Side Panel" width="800" />
</p>

### Guided First-Run Onboarding & Visual Placement
Pick your main language and up to two target languages, grant Accessibility access, download Apple's offline language packs, and preview where the translator opens on your screen.

<p align="center">
  <img src="docs/screenshots/onboarding.png" alt="Translate Turbo First-Run Setup Wizard" width="660" />
</p>

<p align="center">
  <img src="docs/screenshots/placement.png" alt="Translate Turbo Visual Placement Options" width="660" />
</p>

### Optional Dual-Language Mode & Wide Split View
Configure a second target language (e.g., German + English, or German + Spanish) to translate short phrases into both targets simultaneously — or stretch the window wider anytime for a classic side-by-side split view.

<p align="center">
  <img src="docs/screenshots/dual-mode.png" alt="Translate Turbo Dual-Language Mode" width="760" />
</p>

### Customizable Languages, Placement & Offline Packs
Switch your main/target languages, placement mode (`Smart Side`, `Top-Right`, `Top-Left`, `Center`), and manage Apple's offline language packs directly in Settings.

<p align="center">
  <img src="docs/screenshots/settings.png" alt="Translate Turbo Settings" width="660" />
</p>

---

## Key Features

- **Smart Side Placement (Zero Overlap & Draggable)**
  - **Smart Side** automatically detects which half of the screen your cursor is on and opens the compact companion card on the **opposite edge** (`480 × 476` pt) with generous reading margins and a top drag handle.
  - Visible in both the macOS **Dock** and **Menu Bar** (configurable in Settings).
  - Resize wider anytime (`≥ 580` pt) to smoothly switch from the compact vertical stack into a two-column split view, or switch to **Top-Right**, **Top-Left**, or **Center** in Settings.
- **Choose Any Languages (No Hardcoded Defaults)**
  - Supports 20+ languages out of the box (`English`, `German`, `Russian`, `Spanish`, `French`, `Italian`, `Portuguese`, `Polish`, `Ukrainian`, `Dutch`, `Turkish`, `Japanese`, `Korean`, `Chinese`, `Arabic`, `Hindi`, and more).
  - Pick your **Main Language**, **Primary Target**, and an optional **Second Target** during onboarding or in Settings.
- **Global `⌘C + ⌘C` Trigger Anywhere**
  - First `⌘C` works as normal macOS copy.
  - Pressing `⌘C` twice within 400 ms (adjustable `250–650 ms`) grabs the text and translates immediately.
  - Hardware `keyCode` matching (`kVK_ANSI_C`) ensures `⌘C + ⌘C` works consistently across **QWERTY, QWERTZ, and Cyrillic (ЙЦУКЕН)** keyboard layouts.
- **Fast, Lightweight & 100% Offline**
  - Pure Swift 6 + AppKit + SwiftUI compiled with `-Osize` and stripped symbols (`~983 KB` executable, `1.8 MB` total `.app` bundle, zero Electron runtime).
  - Backed by Apple's on-device `Translation` framework (`lowLatency` strategy on macOS 26.4+) with pre-warmed sessions and an in-memory 200-item LRU cache for **0 ms** repeats and `Tab` language flips.
- **Built-in Productivity Extras**
  - Offline text-to-speech (`AVSpeechSynthesizer`) for source and translated text.
  - One-key paste-back (`⌘↵`) to replace highlighted text in the previous app.
  - Local history of your recent 30 translations in the menu bar & Settings.

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| **`⌘C + ⌘C`** | Translate highlighted text from any app |
| **`⌥Space`** | Open translator window manually |
| **`Tab`** | Switch target language |
| **`⌘D`** | Toggle Dual-Language mode |
| **`⌘S`** | Swap source and target languages |
| **`↵` (Enter)** | Copy translation and close panel |
| **`⌘↵`** | Copy translation and paste it back into the previous app |
| **`⌘1` / `⌘2`** | Copy 1st or 2nd card in Dual-Language mode |
| **`⌘,`** | Open Settings |
| **`Esc`** | Close floating panel |

---

## Installation

### Option 1: Direct Download (No Terminal Required)

1. Download **[Translate-Turbo-macOS.dmg](https://github.com/nanavadesign-ui/Translate-Turbo/raw/main/releases/Translate-Turbo-macOS.dmg)**.
2. Open the `.dmg` and drag **Translate Turbo.app** into **Applications**.
3. Launch **Translate Turbo** and complete the quick 3-step welcome wizard.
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

## Project Structure

```text
assets/
├── logo.svg                  # Transparent vector SVG logo (A ⇄ 文)
└── logo-source.webp          # High-res logo artwork for macOS AppIcon
Sources/
├── TranslaterTurboCore/      # Language profile, detector, router, placement math, cache, history, Apple Translation engine
└── TranslaterTurbo/          # macOS app: onboarding wizard, side-docked NSPanel, CGEventTap monitor, vector logo, speech
Tests/
└── TranslaterTurboCoreTests/ # XCTest unit test suite
scripts/
├── generate-icon.swift       # macOS AppIcon.icns & PNG icon generator
├── build-app.sh              # Size-optimized release .app bundler & codesign script
└── package-dmg.sh            # Drag-and-drop macOS .dmg installer creator
docs/
├── assets/                   # Exported app icon PNG
└── screenshots/              # Rendered Retina screenshots
releases/
└── Translate-Turbo-macOS.dmg
```

---

## License

MIT License — see [LICENSE](LICENSE).
