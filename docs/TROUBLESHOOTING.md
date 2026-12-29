# Troubleshooting

## Scoreboard is missing during a match
- Open PES 2017 → **System Settings** (or pause menu) → **Match Screen Settings** → ensure **Time & Score** is set to **ON**.
- Verify `FootballClub_UI_Mod.cpk` is at the **bottom** of `download\DpFileList.bin` (see [T99 Compatibility](T99_COMPATIBILITY.md)).

## Changes don't appear in-game (still vanilla PES 2017 or T99 UI)
1. Open **Football Club Studio → Deploy & Load Order**.
2. Confirm **Auto-deploy package to game download folder** is checked.
3. Click **Auto-Fix Order** so `FootballClub_UI_Mod.cpk` is registered and placed in the bottom slot, then click **Save Order**.
4. Ensure PES 2017 is closed while deploying (`FootballClub_UI_Mod.cpk` cannot be overwritten while the game is running).

## Windows SmartScreen warning ("Windows protected your PC")
`FootballClubStudio.exe` is an independent open-source release and is not commercially code-signed. Click **More info** → **Run anyway**, or build directly from source using `.NET 8 SDK`.

## Full Rebuild or Video Encoding fails
- **Smart Builds** (Strings, Title Version, External Scoreboard Pack, Replay Wipe, CPK Pack, DpFileList) run **100% natively in C#** with zero external tools required.
- **Full Rebuild, Theme Color Recolor, 41 Menu Tiles, and Video Encoding (`.mp4 → .usm`)** require:
  - **Node.js v18+** (`node` on `PATH`)
  - **FFmpeg** (`ffmpeg` on `PATH` or installed via `winget install Gyan.FFmpeg`)
  - A valid PES 2017 `Data\` directory (read-only) for first-time vanilla template extraction.

## Video preview shows a static poster instead of playing
Some exotic containers or codecs (e.g. AV1/HEVC `.mkv` or `.webm`) are not natively decoded by Windows Media Foundation `MediaElement`. Studio automatically falls back to an FFmpeg poster frame — compiling to `.usm` via FFmpeg still works normally, or use standard **H.264 `.mp4`** for full live playback & `Preview Trim`.
