using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

public sealed class AssetCatalogService
{
    private static readonly (string TileName, string DisplayName, string Alias)[] KnownTiles =
    [
        ("dmmTile_exhibition",       "Kick Off / Exhibition",     "exhibition"),
        ("dmmTile_ML",               "Master League",             "ML"),
        ("dmmTile_BL",               "Become a Legend",           "BL"),
        ("dmmTile_UCL",              "UEFA Champions League",     "UCL"),
        ("dmmTile_UEL",              "UEFA Europa League",        "UEL"),
        ("dmmTile_ACL",              "AFC Champions League",      "ACL"),
        ("dmmTile_cup",              "Cup Mode",                  "cup"),
        ("dmmTile_league",           "League Mode",               "league"),
        ("dmmTile_myClub",           "myClub",                    "myClub"),
        ("dmmTile_edit",             "Edit Mode",                 "edit"),
        ("dmmTile_training",         "Training",                  "training"),
        ("dmmTile_quick",            "Quick Match",               "quick"),
        ("dmmTile_friendlyMatch",    "Friendly Match Lobby",      "friendlyMatch"),
        ("dmmTile_onDivisions",      "Online Divisions",          "onDivisions"),
        ("dmmTile_online",           "Online Competition",        "online"),
        ("dmmTile_teamLobby",        "Team Play Lobby",           "teamLobby"),
        ("dmmTile_transfer",         "Transfer / Live Update",    "transfer"),
        ("dmmTile_dataPack",         "Data Pack",                 "dataPack"),
        ("dmmTile_highlight",        "Replay Gallery",            "highlight"),
        ("dmmTile_option",           "Options",                   "option"),
        ("dmmTile_statistic",        "Statistics",                "statistic"),
        ("dmmTile_systemSetting",    "System Settings",           "system"),
        ("dmmTile_exit",             "Exit Game",                 "exit"),
    ];

    public List<CoreArtworkAsset> LoadCoreArtworks(string modRoot)
    {
        string des = Path.Combine(modRoot, "assets");
        var list = new List<CoreArtworkAsset>
        {
            MakeCore(des, "title_screen", "Title Screen (Press Any Button)", "Title Screen (Press Any Button)",
                "Layar utama sebelum masuk menu", "Main title splash before menu",
                "start_screen_football_club_v2.png", "PNG 1920×1080", "titlePressStart"),
            MakeCore(des, "main_bg", "Background Main Menu", "Main Menu Background",
                "Latar belakang layar menu utama", "Primary home menu backdrop",
                "bg_main_menu_v2.png", "PNG 1920×1080", "systemBg"),
            MakeCore(des, "submenu_bg", "Background Submenu & Loading", "Submenu & Loading Background",
                "Latar studio gelap di semua submenu & loading", "Dark studio backdrop across submenus",
                "bg_common_submenu_v2.png", "PNG 1920×1080", "systemBg"),
            MakeCore(des, "splash_corp", "Splash Logo Pembuka", "Opening Splash Logo",
                "Layar splash pembuka sebelum title screen", "Corporate intro splash image",
                "konami_intro_dark_silver_v2.png", "PNG 16:9", "titleCorporate"),
            MakeCore(des, "brand_logo", "Logo Brand Utama", "Primary Brand Logo",
                "Dipakai di chrome, scoreboard, adboard & menu", "Used across chrome, scoreboard & adboards",
                "logo_football_club_transparent.png", "PNG Transparan (~656×175)", ""),
            MakeCore(des, "player_card", "Master Kartu Pemain Shield", "Ultimate Shield Card Master",
                "Frame 3D Gold Shield untuk kartu pemain", "3D Gold Shield frame for player cards",
                "player_card_master.png", "PNG Transparan 1:1 (762×762)", "cmnPlayer"),
        };
        return list;
    }

    private static CoreArtworkAsset MakeCore(
        string desDir, string id, string titleId, string titleEn,
        string subId, string subEn, string relFile, string spec, string filter)
    {
        string full = Path.Combine(desDir, relFile);
        int w = 0, h = 0;
        bool exists = File.Exists(full);
        if (exists)
        {
            (w, h) = ReadImageDimensionsNoLock(full);
        }
        return new CoreArtworkAsset
        {
            Id = id,
            TitleId = titleId,
            TitleEn = titleEn,
            SubtitleId = subId,
            SubtitleEn = subEn,
            RelativeDesignPath = relFile,
            FullPath = full,
            RecommendedSpec = spec,
            BinFilter = filter,
            Width = w,
            Height = h,
            Exists = exists
        };
    }

    public List<MenuTileAsset> LoadMenuTiles(string modRoot, StudioSettings settings)
    {
        string tileDir = Path.Combine(modRoot, "assets", "tiles_all_42");
        string customDir = Path.Combine(modRoot, "assets", "custom_photos");
        var customFiles = Directory.Exists(customDir)
            ? Directory.GetFiles(customDir, "*.*", SearchOption.TopDirectoryOnly)
            : [];

        string? FindCustom(string tileName, string alias)
        {
            foreach (string f in customFiles)
            {
                string stem = Path.GetFileNameWithoutExtension(f);
                if (stem.Equals(tileName, StringComparison.OrdinalIgnoreCase)
                    || (!string.IsNullOrEmpty(alias) && stem.Equals(alias, StringComparison.OrdinalIgnoreCase)))
                    return f;
            }
            return null;
        }

        var result = new List<MenuTileAsset>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (var (tileName, display, alias) in KnownTiles)
        {
            string png = Path.Combine(tileDir, tileName + ".png");
            if (!File.Exists(png)) continue;
            seen.Add(tileName);
            settings.TileFocusOverrides.TryGetValue(tileName, out var ov);
            result.Add(new MenuTileAsset
            {
                TileName = tileName,
                DisplayName = display,
                CategoryAlias = alias,
                CompiledPngPath = png,
                CustomPhotoPath = FindCustom(tileName, alias),
                FocusX = ov?.FocusX ?? 0.65,
                FocusY = ov?.FocusY ?? 0.35
            });
        }

        // Also include remaining tiles in tiles_all_42 (all 41 tiles!)
        if (Directory.Exists(tileDir))
        {
            foreach (string png in Directory.GetFiles(tileDir, "*.png").OrderBy(p => p, StringComparer.OrdinalIgnoreCase))
            {
                string stem = Path.GetFileNameWithoutExtension(png);
                if (!seen.Add(stem)) continue;
                string pretty = stem.Replace("dmmTile_", "").Replace("_", " ");
                settings.TileFocusOverrides.TryGetValue(stem, out var ov);
                result.Add(new MenuTileAsset
                {
                    TileName = stem,
                    DisplayName = pretty,
                    CategoryAlias = stem,
                    CompiledPngPath = png,
                    CustomPhotoPath = FindCustom(stem, stem),
                    FocusX = ov?.FocusX ?? 0.65,
                    FocusY = ov?.FocusY ?? 0.35
                });
            }
        }

        return result;
    }

    public void ReplaceCoreArtwork(string sourceImagePath, string targetPngPath)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(targetPngPath)!);
        if (Path.GetExtension(sourceImagePath).Equals(".png", StringComparison.OrdinalIgnoreCase))
        {
            if (!string.Equals(Path.GetFullPath(sourceImagePath), Path.GetFullPath(targetPngPath), StringComparison.OrdinalIgnoreCase))
                File.Copy(sourceImagePath, targetPngPath, overwrite: true);
            return;
        }

        // Convert JPG/BMP via System.Drawing without file-locking; fall back to FFmpeg for WEBP/HEIF/AVIF!
        if (!Path.GetExtension(sourceImagePath).Equals(".webp", StringComparison.OrdinalIgnoreCase))
        {
            try
            {
                byte[] bytes = File.ReadAllBytes(sourceImagePath);
                using var ms = new MemoryStream(bytes);
                using var img = Image.FromStream(ms);
                img.Save(targetPngPath, ImageFormat.Png);
                return;
            }
            catch
            {
                // Fall through to FFmpeg converter below
            }
        }

        ConvertImageToPngViaFfmpeg(sourceImagePath, targetPngPath);
    }

    private static void ConvertImageToPngViaFfmpeg(string sourceImagePath, string targetPngPath)
    {
        string wingetFfmpeg = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Microsoft", "WinGet", "Links", "ffmpeg.exe");
        string bundledFfmpeg = Path.Combine(AppContext.BaseDirectory, "bin", "ffmpeg.exe");
        string? ffmpeg = WorkspaceLocator.FindExecutableOnPath("ffmpeg.exe", bundledFfmpeg, wingetFfmpeg);
        if (string.IsNullOrWhiteSpace(ffmpeg))
            throw new NotSupportedException(
                $"Format gambar '{Path.GetExtension(sourceImagePath)}' memerlukan FFmpeg untuk dikonversi ke PNG. " +
                "Gunakan gambar PNG/JPG atau instal FFmpeg terlebih dahulu.");

        using var proc = Process.Start(new ProcessStartInfo
        {
            FileName = ffmpeg,
            Arguments = $"-y -v error -i \"{sourceImagePath}\" -frames:v 1 \"{targetPngPath}\"",
            RedirectStandardError = true,
            UseShellExecute = false,
            CreateNoWindow = true
        }) ?? throw new InvalidOperationException("Gagal menjalankan FFmpeg untuk konversi gambar.");

        string err = proc.StandardError.ReadToEnd();
        proc.WaitForExit(15000);
        if (proc.ExitCode != 0 || !File.Exists(targetPngPath))
            throw new InvalidOperationException($"Gagal mengonversi gambar ke PNG: {err.Trim()}");
    }

    public string SetCustomTilePhoto(string modRoot, MenuTileAsset tile, string sourceImagePath)
    {
        string customDir = Path.Combine(modRoot, "assets", "custom_photos");
        Directory.CreateDirectory(customDir);

        // Remove any previous override for this tile/alias with different extension
        RemoveCustomTilePhoto(modRoot, tile);

        string ext = Path.GetExtension(sourceImagePath).ToLowerInvariant();
        if (string.IsNullOrEmpty(ext)) ext = ".png";
        string stem = string.IsNullOrWhiteSpace(tile.CategoryAlias) ? tile.TileName : tile.CategoryAlias;

        // Convert WEBP (or non-GDI+ formats) directly to PNG so compose_fc_tiles.ps1 (GDI+) never crashes!
        if (ext is not (".png" or ".jpg" or ".jpeg" or ".bmp"))
        {
            string pngDest = Path.Combine(customDir, stem + ".png");
            ReplaceCoreArtwork(sourceImagePath, pngDest);
            tile.CustomPhotoPath = pngDest;
            return pngDest;
        }

        string dest = Path.Combine(customDir, stem + ext);
        File.Copy(sourceImagePath, dest, overwrite: true);
        tile.CustomPhotoPath = dest;
        return dest;
    }

    public void SaveTileFocusOverrides(string modRoot, StudioSettings settings)
    {
        string path = Path.Combine(modRoot, "assets", "tile_focus_overrides.json");
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var opts = new System.Text.Json.JsonSerializerOptions { WriteIndented = true };
        File.WriteAllText(path, System.Text.Json.JsonSerializer.Serialize(settings.TileFocusOverrides, opts));
    }

    public void SaveCustomTvBugLogo(string modRoot, string sourceImagePath)
    {
        string dest = Path.Combine(modRoot, "assets", "custom_tv_bug.png");
        ReplaceCoreArtwork(sourceImagePath, dest);
    }

    public string GetCustomBallsDir(string modRoot) => Path.Combine(modRoot, "assets", "custom_balls");

    public void SaveCustomBallTexture(string modRoot, string ballId, string sourceImagePath)
    {
        string dir = GetCustomBallsDir(modRoot);
        Directory.CreateDirectory(dir);
        ReplaceCoreArtwork(sourceImagePath, Path.Combine(dir, $"{ballId}_custom.png"));
    }

    public void SaveCustomBallThumb(string modRoot, string ballId, string sourceImagePath)
    {
        string dir = GetCustomBallsDir(modRoot);
        Directory.CreateDirectory(dir);
        ReplaceCoreArtwork(sourceImagePath, Path.Combine(dir, $"{ballId}_thumb.png"));
    }

    public void ResetCustomBall(string modRoot, string ballId)
    {
        string dir = GetCustomBallsDir(modRoot);
        foreach (string suffix in new[] { "_custom.png", "_thumb.png" })
        {
            string p = Path.Combine(dir, ballId + suffix);
            if (File.Exists(p)) File.Delete(p);
        }
    }

    public void CopyVideoSourceToDesign(string modRoot, string target, string sourceMp4Path)
    {
        string destName = target.Equals("wepes_ci", StringComparison.OrdinalIgnoreCase)
            ? "esrb_rating_e_intro.mp4"
            : "intro_video.mp4";
        string dest = Path.Combine(modRoot, "assets", destName);
        if (!string.Equals(Path.GetFullPath(sourceMp4Path), Path.GetFullPath(dest), StringComparison.OrdinalIgnoreCase))
        {
            File.Copy(sourceMp4Path, dest, overwrite: true);
        }
    }

    public void RemoveCustomTilePhoto(string modRoot, MenuTileAsset tile)
    {
        string customDir = Path.Combine(modRoot, "assets", "custom_photos");
        if (!Directory.Exists(customDir)) return;
        foreach (string f in Directory.GetFiles(customDir))
        {
            string stem = Path.GetFileNameWithoutExtension(f);
            if (stem.Equals(tile.TileName, StringComparison.OrdinalIgnoreCase)
                || (!string.IsNullOrEmpty(tile.CategoryAlias) && stem.Equals(tile.CategoryAlias, StringComparison.OrdinalIgnoreCase)))
            {
                File.Delete(f);
            }
        }
        tile.CustomPhotoPath = null;
    }

    public List<VideoAssetInfo> LoadVideos(string modRoot)
    {
        string des = Path.Combine(modRoot, "assets");
        string live = Path.Combine(modRoot, "workspace", "staging");

        VideoAssetInfo Make(string target, string relUsm, string mp4Name)
        {
            string mp4 = Path.Combine(des, mp4Name);
            string usm = Path.Combine(live, relUsm);
            var fi = File.Exists(usm) ? new FileInfo(usm) : null;
            return new VideoAssetInfo
            {
                Target = target,
                OutputUsmRelative = relUsm,
                SourceMp4Path = mp4,
                SourceExists = File.Exists(mp4),
                CompiledUsmExists = fi is not null,
                CompiledUsmBytes = fi?.Length ?? 0
            };
        }

        return
        [
            Make("pv",       Path.Combine("movie", "pv.usm"),       "intro_video.mp4"),
            Make("wepes_ci", Path.Combine("movie", "WEPES_CI.usm"), "esrb_rating_e_intro.mp4"),
        ];
    }

    public static (int Width, int Height) ReadImageDimensionsNoLock(string filePath)
    {
        try
        {
            byte[] bytes = File.ReadAllBytes(filePath);
            using var ms = new MemoryStream(bytes);
            using var img = Image.FromStream(ms, useEmbeddedColorManagement: false, validateImageData: false);
            return (img.Width, img.Height);
        }
        catch
        {
            return (0, 0);
        }
    }
}
