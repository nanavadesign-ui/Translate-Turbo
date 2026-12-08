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
![100% Offline](https://img.shields.io/badge/Engine-Apple_Translation_(Offline)-34C759?style=flat-square)
![Swift 6](https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)

<br />

<a href="https://github.com/nanavadesign-ui/Translate-Turbo/raw/main/releases/Translate-Turbo-macOS.dmg">
  <img src="https://img.shields.io/badge/Download_for_macOS-Translate_Turbo_(.dmg)-6C3BFF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Translate Turbo for macOS (.dmg)" />
</a>

<br />
<sub>Brand kit in <a href="translator-turbo-brand/">translator-turbo-brand/</a> • Vector SVG logo (<a href="assets/logo.svg">assets/logo.svg</a>) • Choose any 20+ supported languages</sub>

</div>

---

Built as a fast, distraction-free alternative to heavy Electron translators. Highlight text anywhere on your Mac, press **`⌘C` twice** (or just click the small icon that appears beside your selection), and an ultra-compact **translation-only card** pops up right next to your selection — never covering the text you are reading — with instant on-device translation and a tiny native footprint. Need the full editor? Press **`⌘E`**, click the **Dock / Menu Bar** icon, or press **`⌥Space`**.

---

<p align="center">
  <img src="docs/assets/hero-banner.png" alt="Translate Turbo Hero Showcase" width="840" />
</p>

## Screenshots

### Ultra-Compact Quick Card (`⌘C + ⌘C` Near Selected Text)
By default (**Near Text + Compact Card**), double-pressing **`⌘C`** opens a minimal translation-only floating card right next to your highlighted text (`Alt`: choose **Full Translator Window** in Settings, or press **`⌘E`** to expand anytime).

<p align="center">
  <img src="docs/screenshots/quick-card.png" alt="Translate Turbo Ultra-Compact Quick Card" width="760" />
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
Switch popup style (`Compact Card` vs `Full Window`), placement mode (`Near Text`, `Smart Side`, `Top-Right`, `Center`), languages, and Apple's offline packs directly in Settings.

<p align="center">
  <img src="docs/screenshots/settings.png" alt="Translate Turbo Settings" width="660" />
</p>

---

## Key Features

- **Ultra-Compact Quick Card & Expandable Full Editor**
  - **Near Text + Text-Adaptive Compact Card (`⌘C + ⌘C`)**: Uses macOS Accessibility text bounds and borderless zero-inset sizing (`CompactCardSizingCalculator` + live SwiftUI geometry tracking) to pop up right beside your selection (`below`, `above`, or `beside` tall selections — zero overlap), automatically stretching cleanly from short 2-word lookups up to long paragraphs. Shows **only the translation** plus subtle Speak, Copy, Expand (`⤢`), and Close (`✕`) controls.
  - **Expand & Collapse Anytime (`⌘E`)**: Expand into the full editor with language switchers, dual targets, source box, swap button, and paste-back (`⌘↵`), or click Collapse (`⤡`) / press **`⌘E`** to shrink right back into the minimalist card. Launching directly from the **Dock**, **Menu Bar**, or **`⌥Space`** opens the full window cleanly centered.
  - **Always-Ready Background Service**: Starts silently in the background via a lightweight user LaunchAgent (`~/Library/LaunchAgents/com.translateturbo.agent.plist`), keeps running invisibly even when you close windows or press `⌘Q` (hiding windows and Dock indicator), and supports full exit via Menu Bar → **Quit Completely** (`⌥⌘Q`).
  - Visible in both the macOS **Dock** and **Menu Bar** (configurable in Settings), with **Near Text**, **Smart Side**, **Top-Right**, and **Center** modes.
- **Choose Any Languages with Custom Vector Flags**
  - Built-in bespoke CoreGraphics vector flag icons (`LanguageFlagIcon`) for 20+ supported languages (`English`, `German`, `Russian`, `Spanish`, `French`, `Italian`, `Portuguese`, `Polish`, `Ukrainian`, `Dutch`, `Turkish`, `Japanese`, `Korean`, `Chinese`, `Arabic`, `Hindi`, and more) — zero pixelated or generic OS emoji flags.
  - Pick your **Main Language**, **Primary Target**, and an optional **Second Target** during onboarding or in Settings.
- **One-Handed Selection Icon**
  - Select text with the mouse (drag, double-click or triple-click) and a tiny brand icon appears right beside the pointer. Click it to open the same compact translation card — no `⌘C` needed.
  - Reads the selection through macOS Accessibility, so your clipboard is never touched, and the click never steals focus from the app you are reading. Password fields are ignored.
  - The icon fades away after a few seconds, or instantly when you click elsewhere, scroll, or press a key. Turn it off any time in Settings → **Show translate icon next to selected text**.
  - Works in apps that expose their selected text through macOS Accessibility. Chromium/Electron apps are asked once to switch that on, so the very first selection in such an app may need a second try. Where an app exposes nothing, `⌘C + ⌘C` still works everywhere.
- **Global `⌘C + ⌘C` Trigger Anywhere**
  - First `⌘C` works as normal macOS copy.
  - Pressing `⌘C` twice within 400 ms (adjustable `250–650 ms`) grabs the text and translates immediately.
  - Hardware `keyCode` matching (`kVK_ANSI_C`) ensures `⌘C + ⌘C` works consistently across **QWERTY, QWERTZ, and Cyrillic (ЙЦУКЕН)** keyboard layouts.
- **Fast, Lightweight & 100% Offline**
  - Pure Swift 6 + AppKit + SwiftUI compiled with `-Osize` and stripped symbols (`1.3 MB` executable, `1.6 MB` total `.app` bundle, zero Electron runtime), featuring a flat hairline macOS interface with unified segmented controls and tabular monospace telemetry.
  - Backed by Apple's on-device `Translation` framework (`lowLatency` strategy on macOS 26.4+) with background pre-warming of installed language pairs, parallel availability checks, adaptive clipboard/typing responsiveness (`3–22 ms` capture polling), **Smart Wait** (`42 ms`) + 120 Hz spring animations without layout jumps, and a **persistent 500-item LRU cache** for instant **0 ms** repeats across restarts.
  - Custom studio **About Translate Turbo** panel (`AboutHero.jpg`) and styled drag-and-drop macOS `.dmg` installer.
- **Built-in Productivity Extras**
  - Offline text-to-speech (`AVSpeechSynthesizer`) for source and translated text.
  - One-key paste-back (`⌘↵`) to replace highlighted text in the previous app.
  - Local history of your recent 30 translations in the menu bar & Settings.

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| **`⌘C + ⌘C`** | Show ultra-compact translation card near selected text |
| **Select text → click icon** | Same card, one-handed: click the small icon that appears beside the pointer |
| **`⌥Space`** | Open full translator window manually |
| **`⌘E`** | Expand compact card / collapse back to mini card |
| **`Tab`** | Switch target language |
| **`⌘D`** | Toggle Dual-Language mode |
| **`⌘S`** | Swap source and target languages |
| **`↵` (Enter)** | Copy translation and close panel |
| **`⌘↵`** | Copy translation and paste it back into the previous app |
| **`⌘1` / `⌘2`** | Copy 1st or 2nd card in Dual-Language mode |
| **`⌘,`** | Open Settings |
| **`⌘W` / `Esc`** | Close current window or floating panel |
| **`⌘Q`** | Hide windows and Dock icon to background (keeps `⌘C + ⌘C` active) |
| **`⌥⌘Q`** | Quit Translate Turbo completely (or via Menu Bar → **Quit Completely**) |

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

`--install` re-signs the installed copy with your `Apple Development` certificate when one is in your keychain (or with `CODESIGN_IDENTITY=<name>`), so macOS keeps the Accessibility permission across rebuilds. Without a certificate the app is signed ad-hoc and you must toggle Accessibility off and on after every reinstall.

Run the unit test suite:

```zsh
swift test
```

---

## Project Structure

```text
assets/
└── logo.svg                  # Brand vector mark (Ultraviolet + Pink + Spark)
translator-turbo-brand/       # Full brand kit (SVG, PNG, PDF/EPS, macOS/iOS app icons, Brand-Sheet.pdf)
Sources/
├── TranslaterTurboCore/      # Language profile, detector, router, placement & compact-sizing math, cache, history, Apple Translation engine
└── TranslaterTurbo/          # macOS app: onboarding wizard, borderless adaptive card, CGEventTap monitor, brand views, speech
Tests/
└── TranslaterTurboCoreTests/ # XCTest unit test suite
scripts/
├── generate-icon.swift       # macOS AppIcon.icns, menu bar template, and PNG generator
├── build-app.sh              # Size-optimized release .app bundler & codesign script
└── package-dmg.sh            # Drag-and-drop macOS .dmg installer creator
docs/
├── assets/                   # Exported app icon PNG & light/dark SVG horizontal lockups
└── screenshots/              # Rendered Retina screenshots
releases/
└── Translate-Turbo-macOS.dmg
```

---

## License

MIT License — see [LICENSE](LICENSE).
