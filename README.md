<p align="center">
  <img src="./docs/assets/og-banner.png" alt="Reword — Type. Fix. Humanize. Reply." width="100%" />
</p>

<h1 align="center">Reword for iOS</h1>

<p align="center">
  <strong>Type. Fix. Humanize. Reply.</strong><br />
  A full daily QWERTY iPhone keyboard built with SwiftUI and <code>xtool</code> — 20 writing actions, 4 studio themes, voice note transcription, and 9 BYOK AI providers. Zero accounts, zero keystroke logging.
</p>

<p align="center">
  <a href="https://theshubzworld.github.io/Reword-iOS/"><strong>🌐 Website</strong></a> ·
  <a href="https://github.com/theshubzworld/Reword-iOS"><strong>GitHub</strong></a> ·
  <a href="https://buymeacoffee.com/shubzworld"><strong>☕ Buy Me a Coffee</strong></a>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/iOS-17%2B-181920?style=flat-square&logo=apple&logoColor=white" />
  <img alt="Version" src="https://img.shields.io/badge/version-2.0.0%20(build%2014)-7c3aed?style=flat-square" />
  <img alt="Toolchain" src="https://img.shields.io/badge/built%20with-SwiftPM%20%2B%20xtool-2563eb?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/license-Apache--2.0-10b981?style=flat-square" />
</p>

---

## Why Reword?

Apple’s built-in Writing Tools hide behind extra menus and rewrite casual texts like corporate HR emails. **Reword** is a full everyday QWERTY keyboard that puts human-sounding writing tools in one calm line right above your keys.

- **Full daily QWERTY:** Lowercase unshifted keys, `123` / `#+=` pages, configurable key height/gap/radius/font/feedback, one-hand layout, smart punctuation, corrections after Space, and cursor scrubbing.
- **Typing feedback** — Under Keyboard > Typing feedback, try Soft (15%), Balanced (30%) or Crisp (50%). Fine-tune the slider or set it to zero for clicks alone. The app saves your choices. Quick settings only change the current keyboard session. Space and Return feel slightly stronger, and holding Backspace limits repeated feedback without slowing deletion. Test clicks in a text field with Reword selected. The in-app preview tests haptics only.
- **Backspace** — Touch to delete immediately. Holding starts repeats after 150 ms by default. Under Keyboard > Typing & Response, set the hold delay (100–500 ms) and repeat speed (Slow 60 ms, Normal 50 ms, Fast 40 ms). Letter timing and Fast typing do not affect Backspace.
- **Quick punctuation** — Swipe sideways or up on the key beside Space. Taps and selection ticks use 20% of your haptic strength. After a tick, lifting inserts the mark without a second vibration. Lift to insert the highlighted mark or drag down to cancel. The popup uses 3–6 symbols and keeps the tap key above its button. In Keyboard > Spacebar shortcuts, tap Popup symbols to replace or reorder alternatives. The hold delay defaults to 60 ms, adjustable from 10 to 300 ms independently of Fast typing.
- **20 built-in writing actions:** `Fix`, `Improve`, `Humanize`, `Reply`, `Rewrite`, `Professional`, `Casual`, `Shorten`, `Expand`, `Simplify`, `Make clearer`, `Summarize`, `Explain`, `Answer`, `Explain code`, `Translate`, `Hinglish`, `Tone`, `Split`, and `Custom` — plus saved custom prompts and a toolbar editor.
- **Smart Text Capture** — Highlight a passage to process just that text, or leave the cursor anywhere to use the entire draft. The keyboard checks both sides and retraces its moves before submitting. If any text is missing, use Select All and Copy in the original app. In the keyboard, open Writing Tools and tap Paste. Check Preview and the character count, then choose Humanize or another action. This uses the copied text directly. If the selection does not match, choose Copy result and paste it over the original in the app. Replace and Undo recheck the text and edit in small groups, checking emoji and line breaks individually. If the editor hides too much context, select the original to enable Replace without another AI request. To undo manually, select the exact rewrite and tap Undo. If an interrupted edit cannot be verified, copy the original from the result panel before leaving the keyboard. Scratchpad uses the same selection priority and shows the captured character count and provider.
- **Human tone guardrails:** 5 personas (`Auto`, `Boss`, `Client`, `Friend`, `Bae`), your own writing samples, and an Anti-AI cliché filter.
- **4 studio themes + Auto:** `Graphite Glass`, `Ceramic Frost`, `Warm Paper`, and `OLED Stealth` (plus `Auto` matching iOS Light/Dark Mode).
- **Voice notes & Scratchpad:** Companion SwiftUI app for longer drafts and voice note transcription (Groq `whisper-large-v3-turbo`, OpenAI `gpt-transcribe`, or Gemini).
- **9 BYOK providers — zero subscription:** Bring your own API key for `Groq`, `OpenAI`, `Gemini`, `Claude`, `OpenRouter`, `Cerebras`, `Mistral`, `Ollama`, or any `Custom` OpenAI-compatible endpoint. Includes a **Private Mode** toggle.

---

## Architecture

```text
Reword-iOS/
├── Package.swift                 # SwiftPM manifest (iOS 17+)
├── xtool.yml                     # Bundle ID, iconPath, app & keyboard extension
├── Support/
│   ├── AppIcon.png               # Full-bleed 1024×1024 opaque RGB iOS icon (-5° vector export)
│   ├── RewordApp-Info.plist      # Companion app metadata (v2.0.0, build 14)
│   ├── RewordKeyboard-Info.plist # com.apple.keyboard-service extension
│   └── *.entitlements            # App Group sync container
├── Sources/
│   ├── RewordCore/               # Shared themes, BrandLogo, settings, prompts, Tone Radar, AI client, edit guards
│   ├── RewordApp/                # Companion SwiftUI app (setup, themes, provider setup, voice, scratchpad)
│   └── RewordKeyboard/           # UIInputViewController full QWERTY keyboard & drawers
├── brandkit/exports/             # Editable SVG master (reword-mark.svg) & PNG icon kit
├── Build-Reword.ps1              # Windows WSL2 + xtool staging, build, check & install script
├── Install-Reword-Fast.ps1       # Windows Apple Mobile Device Service relay installer (port 27015)
├── AGENTS.md                     # Build, icon, and verification invariants
└── docs/                         # Unified 4-theme GitHub Pages website (incl. mark.svg & og-banner.png)
```

---

## Build & Install (Windows + WSL2 + `xtool`)

Requires Windows with WSL2 (`RewordUbuntu`), Swift 6.4 Linux toolchain, [`xtool`](https://github.com/xtool-org/xtool) v2, a slimmed Xcode SDK, Python 3, and your Apple signing account (free Apple ID works for personal device installs).

### 1. Build, package, and install on your iPhone

Connect and unlock your iPhone over USB, then run from PowerShell:

```powershell
.\Build-Reword.ps1 -Install
```

Omit `-Install` to build and verify the `.ipa` without deploying. The script uses the Windows Apple Mobile Device Service relay (`port 27015`) to avoid the `usbipd-win` `muxError` stall on newer iPhones.

### 2. First-time iPhone setup

1. *(Free Apple ID only)* **Settings → General → VPN & Device Management** → trust your Apple ID certificate.
2. Enable **Developer Mode** if prompted (**Settings → Privacy & Security → Developer Mode**).
3. Add the keyboard: **Settings → General → Keyboard → Keyboards → Add New Keyboard… → Reword**, then turn on **Allow Full Access** so settings sync and BYOK AI requests work.
4. Open **Reword** → choose your theme and configure any BYOK provider under **Voice & AI**.

---

## Supported BYOK Providers

| Provider | Endpoint | Default Model | Voice Transcription |
| :--- | :--- | :--- | :--- |
| **Groq** | `api.groq.com/openai/v1` | `openai/gpt-oss-20b` | `whisper-large-v3-turbo` |
| **OpenAI** | `api.openai.com/v1` | `gpt-5-mini` | `gpt-transcribe` |
| **Gemini** | `generativelanguage.googleapis.com/v1beta` | `gemini-flash-latest` | Gemini audio |
| **Claude** | `api.anthropic.com/v1` | User-specified | — |
| **OpenRouter** | `openrouter.ai/api/v1` | `openrouter/free` | — |
| **Cerebras** | `api.cerebras.ai/v1` | User-specified | — |
| **Mistral** | `api.mistral.ai/v1` | `mistral-small-latest` | — |
| **Ollama** | Custom local/LAN URL | User-specified | — |
| **Custom** | Any OpenAI-compatible URL | User-specified | — |

---

## Privacy

- **Zero keystroke logging** — normal typing never leaves your iPhone.
- **Direct HTTPS BYOK calls** — text is sent to your chosen provider only when you tap an AI action.
- **No Reword account, no analytics, no telemetry.**
- **Private Mode** available inside preferences.

---

## More Apps by Shubz World

| App | What It Does | Links |
| :--- | :--- | :--- |
| **WinMaid** | Daily Windows storage caretaker, AppData X-Ray & AI model offloader | [Website](https://theshubzworld.github.io/WinMaid/) · [GitHub](https://github.com/theshubzworld/WinMaid) |
| **SliceRing** | Hold Space on any file for a radial wheel of 35+ instant local actions | [Website](https://theshubzworld.github.io/SliceRing/) · [GitHub](https://github.com/theshubzworld/SliceRing) |
| **ShutDaCut** | Local-first AI video editor for Windows with LUTs, captions & GPU export | [Website](https://theshubzworld.github.io/ShutDaCut/) · [GitHub](https://github.com/theshubzworld/ShutDaCut) |
| **RecordME** | Screen recorder, screenshot annotator & instant OCR studio for Windows | [Website](https://theshubzworld.github.io/RecordME/) · [GitHub](https://github.com/theshubzworld/RecordME) |
| **OwliO** | Local-first voice dictation studio for Windows | [Website](https://theshubzworld.github.io/OwliO/) · [GitHub](https://github.com/theshubzworld/OwliO) |
| **LiftDaFrame** | Instant frame extraction & media utility for Windows | [Website](https://theshubzworld.github.io/LiftDaFrame/) · [GitHub](https://github.com/theshubzworld/LiftDaFrame) |

---

## License & Support

Licensed under the [Apache License 2.0](./LICENSE).  
Built by **Shubz World** ([@theshubzworld](https://github.com/theshubzworld)) · [theinstadna.com](https://theinstadna.com) · [Buy Me a Coffee](https://buymeacoffee.com/shubzworld)
