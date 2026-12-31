# FightcadeRewindPlayer v2.0 ⏪🎬📊⏩

[繁體中文版 (README.md)](README.md)

**FightcadeRewindPlayer v2.0** is an all-in-one **Broadcast-Grade Rewind Player, Dual-Wing Live Input HUD, Hardware-Accelerated 60fps MP4 Recording Studio, and Fighting Game Tactical Review & Input Forensics Platform** engineered for Fightcade / FBNeo arcade replays.

Powered by a lightweight Proxy GGPO Hook (`ggponet.dll`), asynchronous remuxing, and live-verified multi-platform tracking engines, it elevates linear Fightcade replays into a complete review & production suite: **seamless rewinding, slow motion, A-B looping, 0ms backbone instant jumps, offline zero-desync replay loading, crisp side-wing input overlays with Super/Potential banners, one-click interactive HTML tactical & forensic reports, and 60fps MP4 exporting**!

> [!NOTE]
> **Important Notes**
> - This tool was developed and tested primarily with *Garou: Mark of the Wolves*, and is deeply verified across **20 major fighting games** with **102 bundled bilingual move databases (22,563 moves)**.
> - Exported match analysis & forensic reports (move rankings, tactical reviews, and input metrics) are **for review and reference ONLY**, and must not be treated as official verdicts or definitive rulings.

---

## 🖼️ Interface & Forensic Report Previews

### 1. Live Replay & Dual-Wing HD Input HUD
<p align="center">
  <img src="assets/v2.0_live_garou_en.png" alt="Garou MOW live replay with English UI and dual-wing HD input HUD" width="48%" />
  <img src="assets/v2.0_live_sf3_akuma.png" alt="SF3.3 live replay with Capcom 6-button HD input waterfall" width="48%" />
</p>
<p align="center">
  <img src="assets/v2.0_live_sf3_combo.png" alt="SF3.3 live combo with dual-wing transparent input overlay" width="75%" />
</p>

### 2. Director Panel, Mini Floating Bar & Progress Orb (`F11`)
<p align="center">
  <img src="assets/v2.0_ui_panel_en.png" alt="Director control panel with 60fps MP4 recording studio" width="480" />
</p>
<p align="center">
  <img src="assets/v2.0_mini_bar.png" alt="Semi-transparent floating mini control bar" width="444" />
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="assets/v2.0_mini_orb.png" alt="Auto-collapsing borderless circular progress orb" width="91" />
</p>

### 3. Interactive Tactical Review & Input Forensics HTML Report
<p align="center">
  <img src="assets/v2.0_report_overview_en.png" alt="HTML Report overview, round progression Gantt timeline, and player analysis" width="85%" />
</p>
<p align="center">
  <img src="assets/v2.0_report_tactics_en.png" alt="Esports tactical analytics: neutral spectrum, cancels with hit-confirm, and side execution check" width="48%" />
  <img src="assets/v2.0_report_anticheat_en.png" alt="APM trend timeline, microswitch recoil Gaussian distribution, and defense reaction bucket" width="48%" />
</p>

---

## 🚀 Quick Start & Upgrading from v1.1

### Fresh Setup:
1. Download the latest release executable **`FightcadeRewindPlayer_v2.0.exe`** from [Releases](https://github.com/Kimwu2000p/FightcadeRewindPlayer/releases).
   - **SHA-256 Checksum**: `549B50A3705BAC042766033947B3974CC1177C9F5930261CC1F16F3555F525B6`
2. Place `FightcadeRewindPlayer_v2.0.exe` inside your **Fightcade root folder** (the directory containing `emulator`, alongside `Fightcade2.exe`).
3. **Online Replays**: Copy any Fightcade replay URL from your browser or lobby (e.g. `https://replay.fightcade.com/fbneo/...`). The app auto-detects clipboard links (or click **Paste**); click **"▶ Launch"** to start.
4. **Offline Replays**: Click **"Load"** or drag-and-drop any `.fcrp` offline replay package or previously exported `.html` report directly into the URL box to watch, rewind, and study matches with **zero desync and no internet connection required**.

> [!WARNING]
> **Upgrading from v1.1.x**
> - Legacy v1.1 releases were named `FightcadeRewindPlayer.exe`, whereas v2.0 uses **`FightcadeRewindPlayer_v2.0.exe`**.
> - Before placing `FightcadeRewindPlayer_v2.0.exe` in your Fightcade folder, please **delete the old `FightcadeRewindPlayer.exe` (and legacy `FightcadeRewindPlayer.bat`)** so launching the old file by mistake won't overwrite the updated v2.0 core files.
> - The built-in update checker (located at the bottom of the `?` User Guide dialog) follows a strict **"check only, never auto-install"** security policy and opens the official GitHub Releases page in your browser when a new version is available.

---

## 🎛️ Director Controls, Practice Tools & Mini Mode

* ⚡ **Probe to EOF**: Fast-forwards through the match to unlock full timeline seeking. While probing, the button turns into an orange-red **"⏹ Stop Probe"** emergency brake so you can pause cleanly at any moment.
* 🧲 **0ms Backbone Magnetic Seeking**: Once probed, evenly spaced golden backbone markers appear along the timeline; hovering within ±5px magnetically snaps to the nearest marker for an **instant 0ms jump**.
* ⏪ **12-Second Hot Ring Buffer**: Visualizes the live instant-rewind buffer so `-3s` and `-10s` steps execute instantly without waiting.
* **0% ~ 90% Jumps & Precision Stepping**: Supports `-30s / -10s / -3s / +3s / +10s / +30s`, `« Start`, `» Continuous Fast-Forward`, `▶ / || Pause` (0-frame drift), and `-1f / +1f` frame-by-frame stepping.
* 🐢 **Slow Motion & A-B Looping**: Toggle **`1x` / `0.5x` / `0.25x`** playback speeds and use **`Set A` / `Set B` / `Clear`** to endlessly repeat a specific spacing sequence or combo.
* ◰ **Mini Floating Bar & Anti-Aliased Progress Orb (`F11`)**: Click **Mini Mode** or press `F11` to shrink into a draggable semi-transparent control bar (with opacity toggle and pin-expand). Two seconds after the mouse leaves, it smoothly collapses into a crisp, borderless circular progress orb (outer ring = full match, inner ring = hot rewind buffer) that expands immediately on hover.
* 🎨 **3 UI Themes & Live Bilingual Switching**: Features **Themes A / B (Dark) and C (High-Contrast Light)**, native Windows 10/11 dark title bars, and instant **English / Traditional Chinese** UI switching.

---

## 🕹️ Live Input Inspector & Dual-Wing Transparent HUD

Click **Inputs** to expand the live dual-player input inspector, or detach it as a floating window for a second monitor or streaming layout:

* **3 Display Modes**: Switch between **Both (Screen HUD + Log)**, **Logs Only**, and **OSD Only**. Scroll back 3 / 5 / 10 seconds in the log, and **single-click any row to jump directly to that frame**.
* **6 Overlay Styles (Default: HD-A)**: Choose classic `Type A / B / C` or high-DPI transparent **`HD-A` (input waterfall) / `HD-B` (arcade stick & buttons) / `HD-C` (live stick motion trail)**. For 6-button Capcom games (`LP/MP/HP/LK/MK/HK`), buttons are rendered with high-contrast **rounded capsules for punches and squared-corner buttons for kicks** for effortless legibility at 60fps.
* **Dual-Wing HUD & Super / Potential Banners**: Displays blue `S` (Super) and red `P` (Potential) standard-facing command prompts verified against actual meter drops and freeze states—zero false banners when meter is empty. Uses **hybrid Z-Order attachment** so overlays stay cleanly above the emulator while playing, automatically yield behind Chrome/chat/main windows when covered, and hide immediately when minimized.
* **102 Bundled Bilingual Move Databases (22,563 Moves)**: Calibrated against official `command.dat` v0.273 with full Traditional Chinese and English move names, auto-synced via version hash whenever you upgrade the EXE. Supports **360° / 720° motions, 585 air-only moves with airborne guardrails, charge supers, overlapping inputs, and keyboard/HitBox shortcuts**.

---

## 📊 Tactical Match Review & Input Forensics Report (`Export Report`)

Click **Export Report** to save the match in three formats (`.html` by default, or switch to `.fcrp` offline replay or `.csv` frame log in the Save dialog):

* **Interactive Bilingual HTML Report (`.html`)**: Includes **Light / Dark mode**, live **English / Traditional Chinese** switching, plain-language labels throughout, and a **27-entry Plain-Language Glossary**. The `.html` file also embeds the offline replay payload so you can drag it right back into the player later.
* **Match Overview & 1P vs 2P Comparison Bar**: Summarizes round-by-round score progression with character tooltips, roster history, a 4-axis playstyle profile, and side-by-side badges for corner control, max combo, execution consistency, and system usage.
* **4 Fighting-Game Tactical Review Modules**:
  1. **① Offense / Defense / Neutral Stance Spectrum**: Breaks down forward, neutral, and back movement, stand vs. crouch guard, and forward/neutral/back jumps using true character facing, cross-referenced with corner positioning.
  2. **② Cancel Precision & Hit-Confirm**: Measures normal-to-special and Super Cancel timing (mean, median, SD) and distinguishes **true hits vs. blocked/chip cancels vs. unconfirmed**.
  3. **③ Execution Error Diagnostics & 1P/2P Side Check**: Tracks left-side vs. right-side success rates along with Early, Late, and Dropped-diagonal misses—every blue frame link jumps straight into the frame-by-frame input table.
  4. **④ Advanced System Coach Dashboard & Spacing Control**: Tailored deep mechanics verified across 20 major fighting games (e.g., *Garou* JD / GC / Breaking / Feint / T.O.P. / S & P Supers; *KOF* MAX / BC / Quick MAX / Counter & Armor / GC-CD & AB / Guard Crush / Stun / Tag; *SF3.3* Stand/Crouch/Air Parry / EX / SA1–3; *Last Blade 2* Sword Modes / Deflect / Super; *SamSho* Rage Max & damage share; plus native max combos and symmetric corner pressure/trapped percentages).
* **13 Physical Anti-Cheat Checks & Controller Fingerprinting**: Evaluates macro likelihood, hold duration distribution, defense reaction times, 1-frame pulses, and anti-jitter guardrails for human players, while identifying the player's controller (**Arcade Stick / D-Pad Controller / HitBox & Keyboard**).

---

## 🏆 Game Analysis Confidence Index

Core anti-cheat input checks (turbo, macros, key binds, reaction timing) work universally across all arcade titles (**~90%–95%** baseline). The overall confidence index below reflects combined accuracy across anti-cheat checks, character/facing detection, move/super precision, hit-confirm, and game-specific mechanics:

| Tier | Confidence | Covered Titles | Verification Summary |
| :--- | :---: | :--- | :--- |
| **Tier S (Flagship)** | **98%** | *Garou: Mark of the Wolves* (`garou`) | Full live verification covering character/facing, S/P supers, airborne guardrails, JD/GC/Breaking/Feint/T.O.P., hit-confirm, and symmetric corner tracking |
| **Tier S (Benchmarks)** | **95%–97%** | *SF III: 3rd Strike* (`sfiii3`), *Super SF2X* (`ssf2x`/`ssf2t`), *KOF '98* (`kof98`), *KOF 2002* (`kof2002`) | Verified across character/facing, move/super precision, system mechanics (Parry/EX/SA, Super/Dizzy, MAX/BC/GC), and symmetric corners |
| **Tier A+ (Full Pipeline)** | **92%–95%** | `kof97`, `kof2000`, `kof2001`, `svc`/`svcsplus`, `lastbld2`, `sfa3`/`sfz3`, `rbff2`, `rbffspec` | Verified roster, facing, move DB, system mechanics, hit-confirm, and spacing control |
| **Tier A (Core Verified)** | **88%–91%** | `kof99`, `sfa`/`sfz`, `rbff1`, `sf2ce`, `samsho4` | Verified roster, facing, gauge/rage, hit-confirm, and core mechanics (wide/variable stages auto-hide corner %) |
| **Tier B+ (System Verified)** | **82%–86%** | *Samurai Shodown V Special* (`samsh5sp`), *KOF 2003* (`kof2003`) | Verified roster, move DB, and key mechanics (rage/corner; active Tag/combos), with engine-limited metrics safely omitted |
| **Tier B (Partial + Move DB)** | **72%–78%** | `lastblad`, `breakrev`/`breakers`, `hsf2`, `vsav`/`vamp`, `mvsc`/`mvc`, `jojoban`, `sfa2`, `samsho2`, `kof94–96`, `sf2`/`sf2hf` | Full anti-cheat checks plus move DB and partial score/gauge support |
| **Tier C (Universal Mode)** | **60%–70%** | Remaining bundled move-DB titles (102 CSVs total, ~65%–70%) and unlisted games (~60%) | Anti-cheat input checks remain active; move rankings and game-specific systems are uncalibrated |

---

## 🎬 MP4 Recording Studio (60fps + GPU Encoding + Wing Burn-In)

Click **● Record** to export any custom highlight clip or full match into 60fps MP4:

* **Auto Hardware Encoding**: Probes and enables **NVIDIA NVENC / Intel QSV / AMD AMF** GPU acceleration automatically (with optimized fast CPU fallback).
* **1080p Input Wing Burn-In**: Check **Burn-in Input Wings** to render the side-wing input waterfall and S/P super banners directly into the exported video with 1:1 layout and colors.
* ⚡ **Turbo Fast-Record**: Renders in the background at maximum speed (or uncheck for 1x real-time watching) with 100% identical frames and audio sync.
* **A. Resolution (4 Presets)**: Native 1x (NeoGeo `320×224` / CPS1–3 `384×224` / PGM `448×224`), `720P`, `1080P`, and `1440P (2K)` (triggers YouTube's sharper VP9 encoder).
* **B. Render Mode (4 Styles)**: Official AdvanceMAME Scale3x + Scanlines, CRT Aperture Grille, Razor Sharp Pixels, or Smooth Bicubic.
* **C. Top Scoreboard & Rank HUD**: Powered by 35 official multi-platform score state machines (supporting KOF 3v3 teams, ties/rematches, and live score sync while scrubbing offline replays), with Modern Bar, Classic Pixel Text, or Off presets.

---

## 📦 Placement & How to Get FFmpeg (Free)

**FFmpeg** is only required for MP4 video exporting (watching, rewinding, and generating HTML reports require no extra software):

### 1. Free Official Sources:
* **Option A (Portable ZIP — Recommended)**:
  Download `ffmpeg-master-latest-win64-gpl.zip` from [https://github.com/BtbN/FFmpeg-Builds/releases](https://github.com/BtbN/FFmpeg-Builds/releases) (or `ffmpeg-release-essentials.zip` from [https://www.gyan.dev/ffmpeg/builds/](https://www.gyan.dev/ffmpeg/builds/)), extract `bin\ffmpeg.exe`, and place it next to this executable or inside the `tools` folder.
* **Option B (One-Line Winget Install)**:
  Open Command Prompt or PowerShell and run:
  ```cmd
  winget install Gyan.FFmpeg
  ```
  Restart the application and it will be auto-detected.

### 2. Path Configuration:
- Place at `Fightcade\tools\ffmpeg.exe` or `Fightcade\ffmpeg.exe`.
- Or click **"Set FFmpeg"** in the recording drawer to select `ffmpeg.exe` anywhere on your PC (automatically verified on selection).

---

## 💡 Why is "Probe to EOF" Required Before Free Seeking?

Fightcade replays are **live input packet streams** rather than pre-rendered videos. At startup, the emulator has only received the first few seconds of inputs. Clicking **"⚡ Probe to EOF"** streams all match packets at high speed, builds an evenly spaced backbone snapshot index, and gathers full-match tactical telemetry—unlocking 0ms jumping, full rewinding, and complete end-of-match reports.

---

## 🛡️ Portable Zero-Residue Design, Stability & Troubleshooting

1. **Zero-Residue Portable Design**: Single portable executable. Official `ggponet.dll` is backed up on launch and restored automatically on exit (or via **Restore DLL**), never affecting online ranked play.
2. **Engine-Level Silence (Zero Noise & Never Touches Windows Mixer)**: v2.0 silences fast-forward/pause directly at the emulator audio driver level—zero audio crackles, and Windows Volume Mixer is never muted or locked even after an unexpected exit.
3. **DirectInput 8 Background Typing Isolation**: Typing in Chrome, Word, or chat apps while probing in the background is 100% isolated from emulator hotkeys and will never interrupt probe speed or controls.
4. **Online Replay Startup Exit**: If an online link exits within 5–10 seconds, the Fightcade stream server (TCP 7100) may be busy or blocked by your firewall. Retry later or use an offline `.fcrp` / `.html` replay.
5. **Antivirus False-Positive Guide**: This is a free community-built tool (with the proxy hook and Lua core published in the `src/` folder). Because the unsigned single-file EXE embeds a proxy DLL for IPC with FBNeo, some antivirus tools may raise a heuristic warning. Whitelisting takes 3 steps:
   1. Open **Windows Security** -> **Virus & threat protection** -> **Manage settings**.
   2. Scroll down to **Exclusions** -> click **Add or remove exclusions**.
   3. Click **Add an exclusion** -> select **Folder** -> add your Fightcade folder.

---

## 🤝 Credits & Community

- Co-engineered, reverse-engineered, and live-verified by **Kim** with **Google DeepMind Gemini AI**.
- **Author's Fightcade ID**: `kimwu2000p`
- GitHub Repository: [https://github.com/Kimwu2000p/FightcadeRewindPlayer](https://github.com/Kimwu2000p/FightcadeRewindPlayer)
- Feel free to challenge, chat, and enjoy classic arcade fighting games together! :)

---

## 💖 Special Thanks

Heartfelt thanks to the **[Fightcade](https://www.fightcade.com/) Team** for creating such an extraordinary matchmaking platform and rollback netplay ecosystem for retro fighting game enthusiasts worldwide. Without Fightcade's remarkable GGPO architecture and vibrant community, this project would not have been possible. Huge respect to the developers who keep the classic fighting game spirit alive!

---

## 📄 License

This project is open-sourced under the [MIT License](LICENSE).  
This is a fan-made, non-commercial tool and does not contain any unauthorized game ROMs or BIOSes. All game trademarks belong to their respective owners.
