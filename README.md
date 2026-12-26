<div align="center">

<img src="./docs/assets/og-banner.png" alt="Reword — Type. Fix. Humanize. Reply." width="100%" />

<br />

### Type. Fix. Humanize. Reply.

**A full daily QWERTY iPhone keyboard built with SwiftUI and `xtool` — 20 writing actions, 4 studio themes, voice notes, and 9 BYOK AI providers.** Zero accounts, zero keystroke logging.

<br />

<a href="#-build--install-windows--wsl2--xtool"><img src="https://img.shields.io/badge/%E2%AC%87%20Get%20Reword-iOS%2017%2B-7c3aed?style=for-the-badge" alt="Get Reword for iOS 17+"></a>&nbsp;
<a href="https://theshubzworld.github.io/Reword-iOS/"><img src="https://img.shields.io/badge/%F0%9F%8C%90%20Website-theshubzworld.github.io%2FReword--iOS-181920?style=for-the-badge" alt="Reword Website"></a>&nbsp;
<a href="https://buymeacoffee.com/shubzworld"><img src="https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-Support%20Reword-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=181920" alt="Buy Me a Coffee"></a>

<br />

[![Platform](https://img.shields.io/badge/iOS-17%2B-181920?style=flat-square&logo=apple&logoColor=white)](https://github.com/theshubzworld/Reword-iOS)
[![Version](https://img.shields.io/badge/version-2.0.0%20(build%2014)-7c3aed?style=flat-square)](https://github.com/theshubzworld/Reword-iOS)
[![Toolchain](https://img.shields.io/badge/SwiftPM%20%2B%20xtool-2563eb?style=flat-square)](#-build--install-windows--wsl2--xtool)
[![License](https://img.shields.io/badge/license-Apache%202.0-10b981?style=flat-square)](LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-f59e0b?style=flat-square)](#-contributing)

<br />

[**Why Reword**](#-why-reword) ·
[**Features**](#-features) ·
[**Build & Install**](#-build--install-windows--wsl2--xtool) ·
[**BYOK Providers**](#-supported-byok-providers) ·
[**Privacy**](#-privacy-by-design) ·
[**Contributing**](#-contributing) ·
[**More Apps**](#-more-apps-by-shubz-world)

</div>

---

## ✨ Why Reword

Apple’s built-in Writing Tools hide behind extra menus and rewrite casual texts like corporate HR emails. **Reword** is a full everyday QWERTY keyboard that puts human-sounding writing tools in one calm line right above your keys.

### Reword at a glance

| | **Reword (iOS)** | Apple Writing Tools | Subscription AI Keyboards |
| :-- | :-: | :-: | :-: |
| Price | **Free, open source** | Built-in (iPhone 15 Pro+) | Monthly subscription |
| 20 one-tap actions + Hinglish + Split | ✅ | Limited | Partial |
| 9 BYOK AI providers + local Ollama | ✅ | ❌ | ❌ |
| Works on any iOS 17+ iPhone | ✅ | Hardware locked | ✅ |
| Keystroke logging / account required | **Never** | Apple account | Account + telemetry |
| 4 studio themes + custom haptics | ✅ | ❌ | Partial |

---

## 🧰 Features

- **Full daily QWERTY:** Lowercase unshifted keys, `123` / `#+=` pages, configurable key height/gap/radius/font/feedback, one-hand layout, smart punctuation, corrections after Space, and cursor scrubbing.
- **Typing feedback:** Under **Keyboard → Typing feedback**, try **Soft (15%)**, **Balanced (30%)**, or **Crisp (50%)**, fine-tune the slider, or set it to zero for clicks alone. Space and Return feel slightly stronger, and holding Backspace limits repeated feedback without slowing deletion.
- **Tuned Backspace:** Touch to delete immediately; holding starts repeats after `150 ms` by default. Adjust hold delay (`100–500 ms`) and repeat speed (`Slow 60 ms`, `Normal 50 ms`, `Fast 40 ms`) under **Keyboard → Typing & Response**.
- **Quick punctuation:** Swipe sideways or up on the key beside Space. Lift to insert the highlighted mark or drag down to cancel. Customize `3–6` popup symbols and hold delay (`10–300 ms`) under **Keyboard → Spacebar shortcuts**.
- **20 built-in writing actions:** `Fix`, `Improve`, `Humanize`, `Reply`, `Rewrite`, `Professional`, `Casual`, `Shorten`, `Expand`, `Simplify`, `Make clearer`, `Summarize`, `Explain`, `Answer`, `Explain code`, `Translate`, `Hinglish`, `Tone`, `Split`, and `Custom` — plus saved custom prompts and a toolbar editor.
- **Smart Text Capture & Safe Replace:** Highlight a passage to process just that text, or leave the cursor anywhere to use the entire draft. Includes Paste fallback in Writing Tools, emoji/line-break safe replacements, and 1-tap Undo.
- **Human tone guardrails:** 5 personas (`Auto`, `Boss`, `Client`, `Friend`, `Bae`), your own writing samples, and an Anti-AI cliché filter.
- **4 studio themes + Auto:** `Graphite Glass`, `Ceramic Frost`, `Warm Paper`, and `OLED Stealth` (plus `Auto` matching iOS Light/Dark Mode).
- **Voice notes & Scratchpad:** Companion SwiftUI app for longer drafts and voice note transcription (Groq `whisper-large-v3-turbo`, OpenAI `gpt-transcribe`, or Gemini).

<details>
<summary><b>🗂️ Project architecture</b></summary>

<br>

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

</details>

---

## 🚀 Build & Install (Windows + WSL2 + `xtool`)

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
4. Open **Reword** → choose your theme and configure any BYOK provider under **AI**.

---

## 🔌 Supported BYOK Providers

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

## 🛡️ Privacy by Design

- **Zero keystroke logging** — normal typing never leaves your iPhone.
- **Direct HTTPS BYOK calls** — text is sent to your chosen provider only when you tap an AI action.
- **No Reword account, no analytics, no telemetry.**
- **Private Mode** available inside preferences to block all cloud requests.

---

## 🤝 Contributing

Contributions are very welcome — whether that's keyboard ergonomics, new writing prompts, themes, or provider support.

1. Fork the repo and branch from `main`:
   ```powershell
   git checkout -b feature/my-improvement
   ```
2. Make your change, then confirm checks pass:
   ```powershell
   python Tests/verify.py
   .\Build-Reword.ps1
   ```
3. Commit and open a Pull Request.

Found a bug or have an idea? [Open an issue](https://github.com/theshubzworld/Reword-iOS/issues).

---

## 🧩 More apps by Shubz World

<table>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/InstaGrab-iOS/">
        <img src="docs/assets/instagrab-icon-128.png" width="36" height="36" alt="InstaGrab" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/InstaGrab-iOS/">InstaGrab</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/InstaGrab-iOS/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/InstaGrab-iOS">GitHub</a><br />
      <sub>Native SwiftUI iPhone app &amp; Share Extension — Quick Grab authorized Instagram Reels, photos &amp; carousels straight to an offline Library and add-only Photos.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/ComfiO/">
        <img src="docs/assets/comfio-icon-128.png" width="36" height="36" alt="ComfiO" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/ComfiO/">ComfiO</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/ComfiO/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/ComfiO">GitHub</a><br />
      <sub>Local-first Windows hub for multiple ComfyUI builds, shared multi-drive model folders, versioned Workflow Vaults &amp; Hugging Face model scanning.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/WinMaid/">
        <img src="docs/assets/winmaid-icon-128.png" width="36" height="36" alt="WinMaid" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/WinMaid/">WinMaid</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/WinMaid/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/WinMaid">GitHub</a><br />
      <sub>Daily Windows storage caretaker — AppData X-Ray, 32× parallel safe cache sweep, C: → D: AI model offloader via NTFS junctions &amp; exact BLAKE2b duplicate hunter.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/SliceRing/">
        <img src="docs/assets/slicering-icon-128.png" width="36" height="36" alt="SliceRing" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/SliceRing/">SliceRing</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/SliceRing/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/SliceRing">GitHub</a><br />
      <sub>Hold <code>Space</code> on any file in Windows Explorer or Desktop for 35+ instant local actions — live exact-KB compression, visual trimmer, 600 DPI PDF to PNG &amp; one-click Undo.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/ShutDaCut/">
        <img src="docs/assets/shutdacut-icon-128.png" width="36" height="36" alt="ShutDaCut" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/ShutDaCut/">ShutDaCut</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/ShutDaCut/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/ShutDaCut">GitHub</a><br />
      <sub>Free, local-first AI video editor for Windows — 60fps multi-track timeline, Groq Whisper word-synced lyrics, Premiere Color &amp; WebAudio EQ, 8 Design Systems &amp; NVIDIA NVENC + optional RTX NGX 4K upscaling.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/RecordME/">
        <img src="docs/assets/recordme-icon-128.png" width="36" height="36" alt="Recordme" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/RecordME/">Recordme</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/RecordME/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/RecordME">GitHub</a><br />
      <sub>Free Windows system-tray screen recorder, 5 ms freeze-frame snip with auto window snap, 13-tool Paint Studio, 65 ms offline OCR &amp; smart auto-zoom motion editor.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/OwliO/">
        <img src="docs/assets/owlio-icon-128.png" width="36" height="36" alt="Owlio" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/OwliO/">Owlio</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/OwliO/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/OwliO">GitHub</a><br />
      <sub>Free, 100% offline Windows voice typing across 100+ languages, 27 Indian languages &amp; Hinglish powered by local Whisper, Bodhan Flex &amp; Parakeet TDT.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="52">
      <a href="https://theshubzworld.github.io/LiftDaFrame/">
        <img src="docs/assets/liftdaframe-icon-128.png" width="36" height="36" alt="LiftDaFrame" />
      </a>
    </td>
    <td>
      <strong><a href="https://theshubzworld.github.io/LiftDaFrame/">LiftDaFrame</a></strong> &nbsp;·&nbsp; <a href="https://theshubzworld.github.io/LiftDaFrame/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/theshubzworld/LiftDaFrame">GitHub</a><br />
      <sub>Free local-first Windows 120 FPS &amp; 4K Video AI studio powered by RIFE optical flow, NVIDIA RTX VSR 4K &amp; DLSS 5.</sub>
    </td>
  </tr>
</table>

---

## 📄 License

Released under the **Apache License 2.0**. See [LICENSE](LICENSE) for the full terms.

<br>

<div align="center">

<img src="docs/assets/reword-icon-128.png" width="44" height="44" alt="Reword icon">

**Reword** · *Type. Fix. Humanize. Reply.*

<sub>Crafted for iOS with ❤️ by <a href="https://github.com/theshubzworld">Shubz World (@theshubzworld)</a> · <a href="https://theinstadna.com">theinstadna.com</a> · Instagram: <a href="https://instagram.com/theinstadna">@theinstadna</a> · <a href="https://instagram.com/shubz.ai.labs">@shubz.ai.labs</a></sub>

<br><br>

<a href="https://buymeacoffee.com/shubzworld"><img src="https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-Support%20Shubz%20World-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=181920" alt="Buy Me a Coffee"></a>

</div>
