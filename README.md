<p align="center">
  <img src="docs/images/monogram.png" alt="FC" width="110"><br><br>
  <img src="docs/images/brand-lockup.png" alt="Football Club" width="440">
</p>

<p align="center">
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/releases"><img src="https://img.shields.io/github/downloads/TheHasCraft/Football-Club-PES2017/total?style=flat-square&amp;label=downloads&amp;color=11E86A" alt="downloads"></a>
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/releases/latest"><img src="https://img.shields.io/github/v/release/TheHasCraft/Football-Club-PES2017?display_name=release&amp;label=version&amp;style=flat-square&amp;color=11E86A" alt="version"></a>
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/stargazers"><img src="https://img.shields.io/github/stars/TheHasCraft/Football-Club-PES2017?label=stars&amp;style=flat-square&amp;color=11E86A" alt="stars"></a>
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-18181B?style=flat-square" alt="Windows 10/11 x64">
  <img src="https://img.shields.io/badge/stack-.NET%208%20%C2%B7%20WPF-18181B?style=flat-square" alt=".NET 8 WPF">
  <img src="https://img.shields.io/badge/mode-Pure--CPK-18181B?style=flat-square" alt="Pure-CPK Mode">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-18181B?style=flat-square" alt="GPL-3.0 License"></a>
</p>

<p align="center">
  <strong>English</strong> | <a href="README.id.md">Bahasa Indonesia</a>
</p>

**Football Club** is a modern Pure-CPK UI overhaul and native Windows desktop customization studio for **Pro Evolution Soccer 2017**. It combines a complete next-gen broadcast & menu redesign with **Football Club Studio** — a pure native C# WPF (`.NET 8`) application featuring real-time 1:1 in-game scoreboard previews, 1-click Broadcast Packs, a 41-tile focal-point editor, a native 16:9 video previewer, and an integrated `DpFileList.bin` load-order manager.

> **No vanilla game files are included.** You need your own copy of Pro Evolution Soccer 2017 (its `Data\` folder is read-only and never modified, and `PES2017.exe` is never patched).
> This project is an independent community UI mod and desktop tool created by **TheHasCraft**, and is not affiliated with or endorsed by Konami Digital Entertainment. Pro Evolution Soccer is a trademark of Konami Digital Entertainment.

<p align="center">
  <img src="docs/images/studio-overview.png" alt="Football Club Studio overview dashboard" width="820">
</p>

## Contents

- [Requirements](#requirements)
- [Recommended companion downloads](#recommended-companion-downloads)
- [Download and quick start](#download-and-quick-start)
- [Studio showcase](#studio-showcase)
- [What's included](#whats-included)
- [T99 Patch & load order compatibility](#t99-patch--load-order-compatibility)
- [Troubleshooting](#troubleshooting)
- [Reporting a bug](#reporting-a-bug)
- [Building from source](#building-from-source)
- [Tests](#tests)
- [Publishing a portable release](#publishing-a-portable-release)
- [Project structure](#project-structure)
- [Contributing](#contributing)
- [Credits & license](#credits--license)

## Requirements

| | Portable Studio (Daily Use) | Full Rebuild / Video Encode / Developer |
|---|---|---|
| **OS** | Windows 10 (1903+) or Windows 11, 64-bit | Windows 10/11, 64-bit |
| **Game** | Pro Evolution Soccer 2017 (`Data\` & `download\`) | Pro Evolution Soccer 2017 (`Data\` & `download\`) |
| **.NET Runtime** | **Not required** (self-contained portable EXE) | [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0) |
| **Node.js** | Required only for full rebuilds & color patches | Node.js v18+ (`node` on `PATH`) |
| **FFmpeg** | Required only for video encoding & wipe previews | FFmpeg (`ffmpeg` on `PATH`) |

**Smart Native Fast-Path:** Switching imported league Broadcast Packs, swapping Replay Wipes, toggling `Hide Version 1.04.01`, rebranding strings, packing `FootballClub_UI_Mod.cpk`, and fixing `DpFileList.bin` run **100% natively in C#** in ~2–4 seconds.

## Recommended companion downloads

**Football Club** is a **UI-only mod** (menus, scoreboards, fonts, player cards, replay wipes, and videos) and works standalone on vanilla PES 2017. It does **not** include squad transfers, team databases, faces, or club kits.

For the complete modern experience (latest squads, transfers, licensed leagues, kits, and club emblems), install an optional third-party database patch before applying Football Club:

| Companion | Purpose | Status | Official Download |
|---|---|---|---|
| **Pro Evolution Soccer 2017** | Base game (`Data\` & `download\`) | Required | Your own legal copy |
| **T99 Patch** *(by Tauvic99)* | Squads, transfers, licensed leagues, kits, & database | Optional *(Recommended)* | **[tauvic99.com](https://tauvic99.com/)** |
| **Stadium Pack / Kit Pack** | Extra stadiums & seasonal kits | Optional | Community PES 2017 releases |

> **Third-party notice:** **T99 Patch** is an independent third-party patch created and maintained by **Tauvic99**. It is not bundled in this repository — please download it directly from **[https://tauvic99.com/](https://tauvic99.com/)**.

## Download and quick start

1. *(Optional, recommended)* Install **T99 Patch** from **[tauvic99.com](https://tauvic99.com/)** first if you want updated teams, transfers, and kits.
2. Download `FootballClubStudio-v1.0.0-win-x64.zip` from the [Releases page](https://github.com/TheHasCraft/Football-Club-PES2017/releases/latest).
3. Extract the archive completely to a folder of your choice (for example `D:\Games\FootballClubStudio`). Do not run it from inside the ZIP.
4. Launch **`FootballClubStudio.exe`**. If Windows shows *"Windows protected your PC"*, click **More info** → **Run anyway** (this release is open-source and not commercially code-signed).
5. On **Overview**, verify that your **PES 2017 Folder** is detected automatically (or click **Browse…** to select it).
6. Customize your color palette, artworks, **Broadcast Packs** (Scoreboard + Live TV + Replay Wipe), or opening videos.
7. Click **Build Mod** (or **Full Rebuild** on first installation) and verify in **Deploy & Load Order** that `FootballClub_UI_Mod.cpk` sits at the bottom slot (click **Auto-Fix Order** if needed).
8. Launch PES 2017 and make sure **Match Screen Settings → Time & Score** is set to **ON**.

## Studio showcase

### Unified Broadcast Packs & 10 Live TV Watermarks
1-click Broadcast Packs automatically pair each Scoreboard with its matching `.usm` Replay Wipe. Selecting **Football Club Official** unlocks 10 broadcast TV watermark styles (`PESN`, `FC`, `beIN SPORTS`, `ESPN`, `Sky Sports`, `TNT SPORTS`, `INDOSIAR`, `DAZN`, `Custom PNG`, `Clean Off`).

<p align="center">
  <img src="docs/images/studio-matchday-fc.png" alt="Football Club Official Broadcast Pack with 10 Live TV Watermarks" width="820">
</p>

### True 1:1 PES 2017 Scoreboard Preview Engine
Every imported league scoreboard (Premier League, UEFA Champions League, LaLiga, Serie A, Bundesliga, Ligue 1, BRI Super League, Piala Indonesia, Piala Presiden, or your own Sider `.zip`) is decoded natively in C# from `game2dPes.bin` (`TXP2` + `NAMP` + `AFP[5]` + `GE2D`) and rendered onto a 16:9 stadium broadcast stage.

<p align="center">
  <img src="docs/images/studio-matchday-epl.png" alt="Premier League real TXP2/AFP5 scoreboard preview inside Football Club Studio" width="820">
</p>

### Native 16:9 Video Preview & Trim Stage
Preview your Main Intro Video and Opening Splash directly inside the Studio with Play/Pause, timeline scrubbing, mute toggle, and **Preview Trim** (`Start` + `Duration`) before encoding to PES 2017 `.usm`.

<p align="center">
  <img src="docs/images/studio-video-player.png" alt="Video and Audio native 16:9 player stage" width="820">
</p>

## What's included

- **Pure-CPK Architecture (`FootballClub_UI_Mod.cpk`, 558 files):** Zero modifications to `PES2017.exe` or vanilla `Data\`.
- **Complete Brand Identity:** Full menu & title screen rebrand to **Football Club** + **© TheHasCraft**, with optional toggle to hide `Version 1.04.01`.
- **Unified Broadcast Packs:** 10 ready-to-use Broadcast Packs + safe Sider `.zip` importer with strict conflict allowlisting and SHA256 deduplication. See [docs/BROADCAST_PACKS.md](docs/BROADCAST_PACKS.md).
- **41 Dynamic Menu Tiles & Core Artworks:** Drag-and-drop image replacement + real-time horizontal/vertical focal-point crop sliders for all 41 tiles.
- **Ultimate Shield Player Card:** 3D Gold Shield frame with live OVR/Position/Name preview.
- **Modern Typography & Controls:** Sharp *Bahnschrift* UI typography, 20 custom Pre-Match/Pause icons, PlayStation 5 DualSense glyphs, and optional Football Club / PS5 menu SFX.
- **Theme Presets & Custom Hex:** Instant switching between *Football Club Green*, *Broadcast Cyan*, *Ultimate Gold*, or any custom hex color (plus 1-click *Sync Menu Accent* to match league broadcast packs).
- **Dual-Language Studio UI:** Clean `English` / `Bahasa Indonesia` dropdown switcher and auto-closing floating toast notifications.

## T99 Patch & load order compatibility

**Football Club** is 100% compatible with third-party patches such as **[T99 Patch](https://tauvic99.com/)**, stadium packs, kit packs, and face packs. Always place `FootballClub_UI_Mod.cpk` at the **bottom** (highest priority) of `download\DpFileList.bin`, or click **Auto-Fix Order** inside **Deploy & Load Order**.

See the complete guide in [docs/T99_COMPATIBILITY.md](docs/T99_COMPATIBILITY.md).

## Troubleshooting

| Symptom | Quick Fix |
|---|---|
| Scoreboard missing in-game | In PES 2017 go to **Match Screen Settings → Time & Score = ON**. |
| Old UI still shows after build | Open **Deploy & Load Order → Auto-Fix Order → Save Order** (make sure `FootballClub_UI_Mod.cpk` is at the bottom). |
| Build fails to overwrite CPK | Close PES 2017 before clicking **Build Mod**. |
| Windows SmartScreen warning | Click **More info → Run anyway** (unsigned open-source binary). |

Full troubleshooting guide: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Reporting a bug

Found a bug or want to request a feature? Open an issue using the templates on the [Issues page](https://github.com/TheHasCraft/Football-Club-PES2017/issues/new/choose) and attach your Build Console log or screenshot.

## Building from source

```powershell
git clone https://github.com/TheHasCraft/Football-Club-PES2017.git
cd Football-Club-PES2017

# Build Studio Desktop App (Release)
dotnet build .\src\FootballClubStudio.sln -c Release

# Launch Studio
.\src\FootballClubStudio.App\bin\Release\net8.0-windows\FootballClubStudio.exe
```

Optional CLI full rebuild (without opening GUI):

```powershell
powershell -ExecutionPolicy Bypass -File .\pipeline\build_all.ps1 -Deploy
```

## Tests

The xUnit suite validates CPK round-trip packing, WESYS compression, `DpFileList.bin` load-order health, `all.str` & `titlePressStart.bin` binary patching, Sider ZIP allowlist + SHA256 deduplication, Broadcast Pack pairing, and 1080p TXP2/AFP5 league scoreboard rendering:

```powershell
dotnet test .\src\FootballClubStudio.sln -c Release
```

## Publishing a portable release

Package a clean, self-contained Windows x64 portable build + public ZIP into `dist\` (automatically excluding `workspace\vanilla_backup\` Konami files):

```powershell
powershell -ExecutionPolicy Bypass -File .\pipeline\publish_release.ps1 -Version 1.0.0 -Zip
```

## Project structure

```text
Football-Club-PES2017/
├── .github/                       # Issue templates & Windows Build/Release CI workflow
├── src/                           # C# .NET 8 WPF Studio (App, Core Binary Engine, Tests)
├── pipeline/                      # PowerShell & Node.js composers, patchers, publish_release.ps1
├── assets/                        # Source artwork, 41 tiles, presets/, intro videos, theme_config.json
├── workspace/                     # Local build staging (gitignored: vanilla_backup, staging, output)
├── dist/                          # Published self-contained portable releases (gitignored)
├── docs/                          # Architecture, Broadcast Packs, T99 compatibility & screenshots
├── CHANGELOG.md
├── LICENSE
├── README.md                      # English documentation
└── README.id.md                   # Indonesian documentation
```

Deep dive into the binary pipeline and rendering architecture: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Contributing

Contributions are welcome — whether adding a new UI language in `Loc.cs`, improving WPF views, fixing bugs, or expanding pipeline tests.

1. Fork the repository and create a feature/fix branch from `main`.
2. Ensure `dotnet build .\src\FootballClubStudio.sln -c Release` and `dotnet test` pass with zero errors.
3. Open a Pull Request — GitHub Actions CI automatically verifies build, tests, and pipeline syntax.

Read the full guidelines in [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md).

## Credits & license

- Created and maintained by **TheHasCraft** (`© TheHasCraft`).
- Tested alongside **[T99 Patch](https://tauvic99.com/)** by **Tauvic99** (third-party PES 2017 database patch — distributed separately on [tauvic99.com](https://tauvic99.com/)).
- Shoutout to the PES 2017 Sider scoreboard modding community for compatible league broadcast binaries.
- Desktop UI built with [.NET 8 WPF](https://github.com/dotnet/wpf), [WPF-UI](https://github.com/lepoco/wpfui), and [CommunityToolkit.Mvvm](https://github.com/CommunityToolkit/dotnet), styled after [shadcn/ui](https://ui.shadcn.com).
- Licensed under the [GNU General Public License v3.0](LICENSE).
