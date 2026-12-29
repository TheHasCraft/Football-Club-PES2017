# Broadcast Packs & Live TV Watermarks

**Football Club Studio** includes a **Unified 1-Click Broadcast Pack** system so your in-game Scoreboard, TV Watermark, and Replay Wipe Transition always stay cohesive.

## Included Broadcast Packs

| Broadcast Pack | Scoreboard | Replay Wipe (`.usm`) | TV Watermark |
|---|---|---|---|
| **Football Club Official** | Vertical Stacked (Theme Accent) | Football Club 60fps Ribbon | **10 Live TV Styles + Custom PNG** |
| **Premier League** | Official EPL Broadcast | Premier League Wipe | Built-in (`SETANTA SPORTS`) |
| **UEFA Champions League** | Official UCL Broadcast | UCL Star Wipe | Clean Broadcast |
| **LaLiga** | Official LaLiga Broadcast | LaLiga Wipe | Clean Broadcast |
| **Serie A** | Official Serie A Broadcast | Serie A Wipe | Clean Broadcast |
| **Bundesliga** | Official Bundesliga Broadcast | Bundesliga Wipe | Clean Broadcast |
| **Ligue 1** | Official Ligue 1 Broadcast | Ligue 1 Wipe | Clean Broadcast |
| **BRI Super League** | Official Indonesian League | Football Club 60fps Ribbon *(default)* | Built-in (`INDOSIAR`) |
| **Piala Indonesia** | Official Cup Broadcast | Piala Indonesia Wipe | Built-in (`INDOSIAR LIVE`) |
| **Piala Presiden** | Official Cup Broadcast | Piala Presiden Wipe | Built-in (`INDOSIAR HD`) |

## 10 Live TV Watermark Styles (Football Club Official)

When **Football Club Official** is selected in **Matchday & Presets**, a 5×2 selector appears directly beneath the 16:9 preview stage:

- `LIVE | PESN` · `LIVE | Football Club` · `beIN SPORTS` · `ESPN LIVE` · `Sky Sports LIVE`
- `TNT SPORTS LIVE` · `INDOSIAR LIVE` · `DAZN LIVE` · `Custom PNG` *(upload your own transparent channel logo)* · `Clean (Off)`

## Importing External Sider Scoreboard Packs (`.zip`)

1. Open **Matchday & Presets → Broadcast Packs**.
2. Click **Import Pack (.zip)** and select any Sider or CPK scoreboard archive.
3. Studio automatically applies a **strict Pure-CPK allowlist**:
   - **Allowed:** `common/menu/licence/*.bin` (scoreboard & TV overlay binaries) and CRID-verified `common/menu/fade/*.usm` (replay wipes).
   - **Automatically Blocked:** Menu backgrounds (`systemBg*`), fonts (`pes_fnt*`), club emblems (`emblem_*`), and Sider `.lua`/`.ini` files — preventing conflicts with Football Club UI or T99 Patch.
   - **SHA256 Deduplication:** Exact binary duplicates inside multi-league ZIP packs are skipped automatically.
4. Click any imported pack's subtle trash icon to delete it cleanly (the built-in **Football Club Official** pack is protected).

## Real-Time In-Game Preview Engine

Every imported league scoreboard is rendered live by Studio's native C# PES 2017 scene-graph decoder (`InGamePreviewRenderer.cs`), parsing `WESYS → TXP2 (LZSS0 + ARGB8888 tex[0] & tex[1]) → NAMP → AFP[5] game2d_score → GE2D shape20 → game2dPesLayout.bin` directly onto a 16:9 stadium pitch stage.
