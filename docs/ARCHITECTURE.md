# Football Club Studio — Technical Architecture

## Repository Layout

```text
PES2017_UI_Mod/
├── FootballClubStudio.lnk         # 1-click launcher shortcut to Studio EXE
├── src/                           # C# .NET 8 WPF Desktop Studio & Core Binary Engine
│   ├── FootballClubStudio.sln
│   ├── FootballClubStudio.App/    # WPF UI (shadcn/ui Zinc Dark, MVVM, Localization)
│   ├── FootballClubStudio.Core/   # Native C# binary codecs, preview renderer & orchestrator
│   └── FootballClubStudio.Tests/  # xUnit automated test suite
├── pipeline/                      # Automated PowerShell & Node.js asset build pipeline
│   ├── lib/                       # Shared C# DDS/TXP2 helper & Node CPK/WESYS codec
│   ├── build_all.ps1              # Master 11-step full rebuild CLI
│   ├── publish_release.ps1        # Self-contained portable win-x64 release packager
│   └── compose_* / patch_* / build_*
├── assets/                        # Source design assets, presets & active theme config
│   ├── theme_config.json          # Active theme palette, brand & broadcast preset config
│   ├── tile_focus_overrides.json  # Per-tile crop focal-point overrides (41 menu tiles)
│   ├── presets/
│   │   ├── scoreboards/           # Imported league scoreboard binaries (licence/*.bin)
│   │   └── transitions/           # Replay wipe transitions (WEPESwipe_hd.usm)
│   ├── tiles_source_raw/          # Raw source images for 41 dynamic menu tiles
│   └── *.png, *.mp4               # Title screen, backgrounds, player card, intro videos
├── workspace/                     # Local build working directory (gitignored)
│   ├── vanilla_backup/            # Read-only extracted PES 2017 vanilla templates
│   ├── staging/                   # Assembled 554 mod files prior to CPK packing
│   └── output/                    # Compiled FootballClub_UI_Mod.cpk & contact sheet
├── dist/                          # Published self-contained portable releases (gitignored)
└── docs/                          # Technical architecture & engineering guides
```

## Build & Render Architecture

```mermaid
flowchart LR
    A["assets/ (PNG, MP4, presets, theme_config.json)"] --> B["FootballClubStudio.App (WPF .NET 8)"]
    V["PES 2017 Data/ (Read-Only Vanilla)"] --> C["workspace/vanilla_backup/"]
    B --> D["FootballClubStudio.Core (C# Native Engine)"]
    B --> E["pipeline/ (PowerShell & Node.js Composers)"]
    C --> D
    C --> E
    D --> F["workspace/staging/ (554 Mod Files)"]
    E --> F
    F --> G["CpkArchive.PackAndVerify() -> workspace/output/FootballClub_UI_Mod.cpk"]
    G --> H["PES 2017 download/ + DpFileList.bin (Bottom Priority)"]
```

## Key Engineering Guarantees

1. **100% Pure-CPK & Non-Destructive:** Original `PES2017.exe` and `Data\dt*.cpk` archives are strictly read-only. All edits compile into a single `download\FootballClub_UI_Mod.cpk` placed at the bottom of `DpFileList.bin` (highest override priority — fully compatible with third-party patches such as T99 Patch by Tauvic99, stadium packs, and kit packs).
2. **True PES 2017 Scoreboard Preview Engine (`InGamePreviewRenderer.cs`):** Parses real `game2dPes.bin` (`WESYS` → `TXP2` `LZSS0 + ARGB8888` `tex[0]` & `tex[1]` → `NAMP` sprite rects → `AFP[5] game2d_score` display list & `GE2D shape20` clip path → `game2dPesLayout.bin`) onto a virtual `1920×1080` canvas scaled to `1280×720`.
3. **Portable-First Detection (`WorkspaceLocator.cs`):** If `assets\theme_config.json` and `pipeline\` sit alongside `FootballClubStudio.exe`, Studio automatically runs in self-contained portable mode with zero manual path setup.
4. **Safe Sider Import (`PresetLibraryService.cs`):** Uses a strict filename allowlist (`common/menu/licence/*.bin` and CRID-verified `common/menu/fade/*.usm`) plus SHA256 bucket deduplication so menu backgrounds, fonts, club emblems, and Sider Lua scripts never overwrite Football Club UI or T99 Patch assets.
