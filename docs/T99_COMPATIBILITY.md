# Companion Patches & T99 Patch Compatibility Guide

**Football Club** is a **UI-only Pure-CPK mod** (`download\FootballClub_UI_Mod.cpk`). It works standalone on vanilla PES 2017 and never modifies `PES2017.exe` or original `Data\dt*.cpk` archives.

Because **Football Club** focuses exclusively on menus, scoreboards, fonts, player cards, replay wipes, and intro videos, it does **not** bundle squad updates, transfers, kits, faces, or club databases.

## Recommended Third-Party Companion Downloads

| Companion | Purpose | Status | Official Source |
|---|---|---|---|
| **T99 Patch** *(by Tauvic99)* | Updated squads, transfers, licensed leagues, kits, emblems, and database | Optional *(Highly Recommended)* | **[tauvic99.com](https://tauvic99.com/)** |
| **Stadium Pack / Kit Pack** | Extra stadiums and seasonal kits | Optional | Community PES 2017 releases |

> **Third-Party Notice:** **T99 Patch** is an independent third-party patch created and maintained by **Tauvic99**. It is **not** included in this repository — please download it directly from the creator's official website at **[https://tauvic99.com/](https://tauvic99.com/)**.

## Recommended Installation Order

1. Install **Pro Evolution Soccer 2017** (base game).
2. *(Optional / Recommended)* Download and install **T99 Patch** from **[https://tauvic99.com/](https://tauvic99.com/)** (and any optional Stadium Pack or Kit Pack).
3. Run **Football Club Studio**, customize your setup, and click **Build Mod** (or **Full Rebuild** on first run).
4. Open **Deploy & Load Order** and click **Auto-Fix Order** to ensure `FootballClub_UI_Mod.cpk` sits at the bottom slot.

## The Golden Rule of `DpFileList.bin`

In PES 2017, CPK files listed in `download\DpFileList.bin` are loaded **top to bottom** — the **bottom entry always has the highest priority**.

Example healthy load order alongside **T99 Patch**:

```text
1. v21_unicolor.cpk             [T99 Patch — by Tauvic99]
2. v21_liveupd.cpk              [T99 Patch — by Tauvic99]
3. v21_datapack.cpk             [T99 Patch — by Tauvic99]
4. STADIUMPACK V2.cpk           [Optional]
5. KITPACK 26-27 ALL TEAMS.cpk  [Optional]
6. FootballClub_UI_Mod.cpk      [Football Club — MUST BE AT BOTTOM]
```

> **Note if using a manual DpFileList Generator:** Because `FootballClub_UI_Mod.cpk` starts with `F`, alphabetical sorting places it above `v21_*.cpk`. Always move `FootballClub_UI_Mod.cpk` to the **bottom row**, or simply use the 1-click **Auto-Fix Order** button inside **Football Club Studio** (which updates both `DpFileList.bin` and Baris XML automatically).

### Why Nothing Conflicts
- **Database, squads, transfers, faces, kits, and club emblems** stay 100% intact from **T99 Patch**.
- **Menus, 41 tiles, Bahnschrift fonts, PS5 buttons, player card shield, scoreboard, replay wipe, and title branding** cleanly override older UI assets because `FootballClub_UI_Mod.cpk` sits at the bottom slot.
