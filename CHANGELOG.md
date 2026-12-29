# Changelog

All notable changes to **Football Club UI Mod & Studio** are documented here.

## [1.0.0] — 2026-12-29
### Initial Public Release
- **Pure-CPK PES 2017 UI Overhaul (`FootballClub_UI_Mod.cpk`, 558 compiled files):**
  - Complete brand overhaul to **Football Club** + **© TheHasCraft** across menu & title strings, with optional toggle to hide `Version 1.04.01`.
  - Vertical stacked **Football Club Official** scoreboard, **Ultimate Shield** 3D Player Card, 41 dynamic menu tiles, crisp *Bahnschrift* typography, 20 custom Pre-Match/Pause icons, PlayStation 5 DualSense button glyphs, 60fps Ribbon replay wipe, and optional Football Club / PS5 menu SFX.
  - 100% compatible with **T99 Patch v21**, stadium packs, and kit packs via bottom-priority `DpFileList.bin` load order.
- **Football Club Studio (Native Windows Desktop App — C# `.NET 8` WPF):**
  - Authentic `shadcn/ui` Monochrome Zinc Dark interface with symmetrical titlebar, `English` / `Bahasa Indonesia` dropdown switcher, and auto-closing floating toast notifications.
  - **Studio Overview:** Clean status strip + interactive 2×2 Visual Image Cards (*Title Screen*, *Active Scoreboard*, *Replay Transition*, *Player Card*).
  - **Appearance & Tiles:** Theme presets (*FC Green*, *Broadcast Cyan*, *Ultimate Gold*, custom hex), drag-and-drop core artwork replacement, and real-time focal-point crop controls for all 41 menu tiles.
  - **Matchday & Presets (Unified Broadcast Packs):** 1-click Broadcast Packs with matched `.usm` Replay Wipes, 10 contextual Live TV watermarks (+ Custom PNG) for *Football Club Official*, real 1:1 C# `game2dPes.bin` (`TXP2`/`NAMP`/`AFP[5]`/`GE2D`) in-game preview renderer, safe Sider `.zip` importer with SHA256 deduplication, and 1-click *Sync Menu Accent*.
  - **Video & Audio:** Native 16:9 video preview player with FFmpeg poster thumbnails, scrubber timeline, `Preview Trim`, `.mp4 → .usm` encoding, and menu SFX toggle.
  - **Deploy & Load Order:** Built-in `DpFileList.bin` editor with 1-click **Auto-Fix Order**, Smart Native Fast-Path (~2–4s), and portable `win-x64` release packager (`pipeline/publish_release.ps1`).
