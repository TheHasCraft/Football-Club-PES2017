# Changelog

All notable changes to **Football Club UI Mod & Studio** are documented here.

## [1.1.0] — 2027-01-02
### Added
- **Live 1:1 PES 2017 Main Menu (`HOME`) Color Preview:** Replaced the static Title Screen-only canvas in *Appearance & Tiles* with a real-time in-game Main Menu preview (`VERSUS`, `myClub`, `TRAINING` with active tile art & submenu backdrop) + 1-click `Main Menu | Title Screen` switcher and live `Primary` / `Deep` hex token chips.
- **9 Curated Theme Profiles + Custom Named Presets:** Expanded from 3 to 9 built-in color palettes (*FC Green*, *Broadcast Cyan*, *Ultimate Gold*, *Champions Blue*, *Premier Violet*, *LaLiga Coral*, *Derby Crimson*, *Volta Amber*, *Platinum Mono*) plus Save/Delete custom named theme profiles.
- **3D Match Ball Studio & Fox Engine `ball.model` 3D Mesh Rasterizer:** Added the *Match Balls* tab for `ball018`, `ball016`, and `ball000` (3D on-pitch DDS + `256×256` DXT3 2D menu thumbnails) powered by a native 2×-SSAA Fox Engine `ball.model` 3D mesh rasterizer (`BallMeshRenderer.cs` & `compose_fc_3d_pkgD.ps1`).
- **`DpFileList Generator 1.3`-Class CPK Upload & Load-Order Manager:** Added async drag-and-drop & multi-file `.cpk` upload (Copy/Move mode), 31-character PES 2017 filename safety guard, DLC version selector (`0`–`3`), Check/Uncheck All, per-row delete, and safe auto-placement above `FootballClub_UI_Mod.cpk`.
- **Authentic Broadcast TV Watermarks & Dedicated BRI Super League 60fps Replay Wipe:** Added 6 broadcast-accurate watermark PNGs (`Indosiar`, `beIN SPORTS`, `ESPN`, `Sky Sports`, `TNT SPORTS`, `DAZN`) shared 1:1 between Studio and in-game `game2dPes.bin`, paired `indonesia_super_league` with a bespoke 60fps BRI Super League `.usm` wipe, and added a custom `.usm`/`.mp4` wipe importer.
- **PES 2006 Classic Menu SFX Profile & Custom Audio Override:** Added retro PES 6 / WE10 metallic menu SFX (default), 3-way switcher (`PES 2006 Classic` / `Football Club PS5` / `PES 2017 Original`), and local `.wav`/`.mp3` override support (`assets/custom_sfx/`).

### Fixed
- **Piala Indonesia & Piala Presiden Scoreboard Symmetry:** Centered both scoreboards in-place (`X = 960.0` / `50.0%` screen center, strict LZSS0 round-trip) via `pipeline/fix_indo_scoreboard_symmetry.js` and calibrated Studio `uirText` team-code alignment (`preview_ingame_v4.png`).
- **Match Ball Texture Cleanup (`ball018`, `ball016`, `ball000`):** Eliminated green blotches inside dark carbon panels on `ball018`, aligned its concentric inverted `FC` emblem cleanly upright on the 3D mesh, removed residual purple speckling on `ball016`, and centered the `FC` emblem at the exact 3D pentagon centroid on `ball000`.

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
