# Reword — Repository Invariants

## Build & Install (Windows → WSL `RewordUbuntu`)
- Use `.\Build-Reword.ps1` (or `.\Build-Reword.ps1 -Install`) — it validates sources via `Tests/verify.py`, stages into `v2-build/`, compiles and runs `core-checks` (`EditGuard.swift`, `DraftScan.swift`, `LocalToneRadar.swift`, `Tests/main.swift`), packages `v2-build/xtool/RewordApp.ipa`, and re-verifies the archive.
- Never overwrite or delete `v1` backup archives (`backup-*.zip`).
- Device installation goes through the existing Windows Apple Mobile Device Service relay on port `27015` (`USBMUXD_SOCKET_ADDRESS=<wsl-gateway>:27015 xtool install --usb ./v2-build/xtool/RewordApp.ipa`).
- If `ani.sidestore.io/v3/get_headers` returns transient HTTP `502`, retry — Apple caches device registration across attempts.

## Icon & Branding Invariants
- `Support/AppIcon.png` must be a **full-bleed opaque `1024×1024` 8-bit RGB PNG** (no alpha channel, no pre-drawn rounded-square border — iOS applies its own squircle mask).
- Master transparent vector mark lives at `brandkit/exports/reword-mark.svg` and `docs/assets/mark.svg` (no square box, `-5°` Sweet Spot lean, `filterUnits="userSpaceOnUse"` on drop shadows so glows never clip).
- In-app logo (`Sources/RewordCore/BrandLogo.swift` → `RewordLogo`) renders natively in SwiftUI on the Home hero card.

## Verification Before Pushing
- Run `python Tests/verify.py` (checks settings, plists, extension rules, App Group, character handling, and icon format).
- Run `node --check docs/app.js` whenever editing the GitHub Pages site.
- Never commit API keys (`gsk_*`, `sk-*`, `ghp_*`, `AKIA*`).
