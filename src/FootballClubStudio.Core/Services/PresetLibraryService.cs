using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

/// <summary>
/// Safe Pure-CPK Preset Library Manager for Scoreboards & In-Game Transition Wipes.
/// Strictly allowlists ONLY broadcast licence binaries & replay fade .usm files during ZIP import
/// so menu backgrounds, Bahnschrift fonts, 20 Pre-Match icons, and T99 Patch club emblems are NEVER overwritten.
/// </summary>
public sealed partial class PresetLibraryService
{
    private static readonly JsonSerializerOptions JsonOpts = new() { WriteIndented = true };

    private static readonly HashSet<string> AllowedLicenceFiles = new(StringComparer.OrdinalIgnoreCase)
    {
        "game2dPes.bin",
        "game2dPes_plate.bin",
        "game2dPes_plateLite.bin",
        "game2dPesCompeWinner.bin",
        "game2dPesEnter.bin",
        "game2dPesLayout.bin",
        "game2dPesPk.bin",
        "licenceTexturePes.bin",
        "resultTeamRecordPes.bin",
        "game2dUcl.bin",
        "game2dUclCompeWinner.bin",
        "game2dUclEnter.bin",
        "game2dUclLayout.bin",
        "game2dUclPk.bin",
        "licenceTextureUcl.bin",
        "resultTeamRecordUcl.bin",
        "game2dEngF.bin",
        "game2dEngFCompeWinner.bin",
        "game2dEngFEnter.bin",
        "game2dEngFLayout.bin",
        "game2dEngFPk.bin",
        "licenceTextureEngF.bin",
        "resultTeamRecordEngF.bin"
    };

    private static readonly HashSet<string> OptionalExtraLicenceFilesToCleanOnFcReset = new(StringComparer.OrdinalIgnoreCase)
    {
        "game2dUcl.bin", "game2dUclCompeWinner.bin", "game2dUclEnter.bin", "game2dUclLayout.bin",
        "game2dUclPk.bin", "licenceTextureUcl.bin", "resultTeamRecordUcl.bin",
        "game2dEngF.bin", "game2dEngFCompeWinner.bin", "game2dEngFEnter.bin", "game2dEngFLayout.bin",
        "game2dEngFPk.bin", "licenceTextureEngF.bin", "resultTeamRecordEngF.bin"
    };

    private sealed class PresetMetadata
    {
        public string Id { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
        public string Category { get; set; } = "Imported";
        public string AccentHex { get; set; } = "#A1A1AA";
    }

    [GeneratedRegex("[^a-z0-9]+", RegexOptions.CultureInvariant)]
    private static partial Regex SlugRegex();

    public string GetScoreboardsRoot(string modRoot) => Path.Combine(modRoot, "assets", "presets", "scoreboards");
    public string GetTransitionsRoot(string modRoot) => Path.Combine(modRoot, "assets", "presets", "transitions");

    /// <summary>
    /// Ensures the built-in Football Club 60fps Ribbon wipe is cached safely so users can switch wipes freely.
    /// </summary>
    public void EnsureBuiltInTransitionBackedUp(string modRoot)
    {
        string fcDir = Path.Combine(GetTransitionsRoot(modRoot), "fc_ribbon");
        string fcWipe = Path.Combine(fcDir, "WEPESwipe_hd.usm");
        if (File.Exists(fcWipe)) return;

        string liveWipe = Path.Combine(modRoot, "workspace", "staging", "common", "menu", "fade", "WEPESwipe_hd.usm");
        if (File.Exists(liveWipe))
        {
            Directory.CreateDirectory(fcDir);
            File.Copy(liveWipe, fcWipe, overwrite: false);
        }
    }

    public List<ScoreboardPresetInfo> ListScoreboardPresets(string modRoot, string currentAccentHex = "#11E86A")
    {
        var transitions = ListTransitionPresets(modRoot);
        var list = new List<ScoreboardPresetInfo>
        {
            new()
            {
                Id = "fc_stacked",
                Name = "Football Club Official",
                Category = "Official",
                IsBuiltIn = true,
                FileCount = 9,
                AccentHex = currentAccentHex,
                SupportsLiveTvOverlay = true,
                PairedTransitionId = "fc_ribbon",
                PairedTransitionName = "Football Club 60fps Ribbon",
                BuiltInTvBugLabel = "10 Live TV Styles + PNG"
            }
        };

        string root = GetScoreboardsRoot(modRoot);
        if (!Directory.Exists(root)) return list;

        foreach (string dir in Directory.GetDirectories(root).OrderBy(d => d, StringComparer.OrdinalIgnoreCase))
        {
            string id = Path.GetFileName(dir);
            if (id.Equals("fc_stacked", StringComparison.OrdinalIgnoreCase)) continue;

            string licDir = Path.Combine(dir, "licence");
            if (!Directory.Exists(licDir)) continue;
            int binCount = Directory.GetFiles(licDir, "*.bin").Length;
            if (binCount == 0) continue;

            var meta = LoadMetadata(dir, id);
            var pairedTr = ResolvePairedTransition(id, transitions);
            list.Add(new ScoreboardPresetInfo
            {
                Id = id,
                Name = meta.Name,
                Category = meta.Category,
                IsBuiltIn = false,
                FolderPath = dir,
                FileCount = binCount,
                AccentHex = meta.AccentHex,
                SupportsLiveTvOverlay = false,
                PairedTransitionId = pairedTr.Id,
                PairedTransitionName = pairedTr.Name,
                BuiltInTvBugLabel = GuessBuiltInTvLabel(id, meta.Name)
            });
        }

        return list;
    }

    public static TransitionPresetInfo ResolvePairedTransition(string scoreboardId, IReadOnlyList<TransitionPresetInfo> transitions)
    {
        var fallback = transitions.FirstOrDefault(t => t.Id.Equals("fc_ribbon", StringComparison.OrdinalIgnoreCase))
            ?? transitions.FirstOrDefault()
            ?? new TransitionPresetInfo();

        if (string.IsNullOrWhiteSpace(scoreboardId) || scoreboardId.Equals("fc_stacked", StringComparison.OrdinalIgnoreCase))
            return fallback;

        // 1) Exact 1:1 match (e.g. england_premier_league -> england_premier_league)
        var exact = transitions.FirstOrDefault(t => t.Id.Equals(scoreboardId, StringComparison.OrdinalIgnoreCase));
        if (exact is not null) return exact;

        // 2) Prefix match for variants (e.g. club_competitions_uefa_champions_league_final -> club_competitions_uefa_champions_league)
        var prefix = transitions
            .Where(t => !t.IsBuiltIn && scoreboardId.StartsWith(t.Id + "_", StringComparison.OrdinalIgnoreCase))
            .OrderByDescending(t => t.Id.Length)
            .FirstOrDefault();
        if (prefix is not null) return prefix;

        return fallback;
    }

    private static string GuessBuiltInTvLabel(string id, string name)
    {
        string s = $"{id} {name}".ToLowerInvariant();
        if (s.Contains("premier")) return "SETANTA SPORTS";
        if (s.Contains("piala_indonesia") || s.Contains("piala indonesia")) return "INDOSIAR LIVE";
        if (s.Contains("piala_presiden") || s.Contains("piala presiden")) return "INDOSIAR HD";
        if (s.Contains("super_league") || s.Contains("super league")) return "INDOSIAR";
        return "Clean Broadcast";
    }

    public List<TransitionPresetInfo> ListTransitionPresets(string modRoot)
    {
        EnsureBuiltInTransitionBackedUp(modRoot);

        string fcWipe = Path.Combine(GetTransitionsRoot(modRoot), "fc_ribbon", "WEPESwipe_hd.usm");
        if (!File.Exists(fcWipe))
            fcWipe = Path.Combine(modRoot, "workspace", "staging", "common", "menu", "fade", "WEPESwipe_hd.usm");

        var list = new List<TransitionPresetInfo>
        {
            new()
            {
                Id = "fc_ribbon",
                Name = "Football Club 60fps Ribbon",
                Category = "Official",
                IsBuiltIn = true,
                FolderPath = Path.GetDirectoryName(fcWipe) ?? string.Empty,
                PrimaryUsmPath = fcWipe,
                FileSizeBytes = File.Exists(fcWipe) ? new FileInfo(fcWipe).Length : 0
            }
        };

        string root = GetTransitionsRoot(modRoot);
        if (!Directory.Exists(root)) return list;

        foreach (string dir in Directory.GetDirectories(root).OrderBy(d => d, StringComparer.OrdinalIgnoreCase))
        {
            string id = Path.GetFileName(dir);
            if (id.Equals("fc_ribbon", StringComparison.OrdinalIgnoreCase)) continue;

            string usm = Path.Combine(dir, "WEPESwipe_hd.usm");
            if (!File.Exists(usm))
                usm = Directory.GetFiles(dir, "*.usm").FirstOrDefault() ?? string.Empty;
            if (string.IsNullOrEmpty(usm) || !File.Exists(usm)) continue;

            var meta = LoadMetadata(dir, id);
            list.Add(new TransitionPresetInfo
            {
                Id = id,
                Name = meta.Name,
                Category = meta.Category,
                IsBuiltIn = false,
                FolderPath = dir,
                PrimaryUsmPath = usm,
                FileSizeBytes = new FileInfo(usm).Length
            });
        }

        return list;
    }

    /// <summary>
    /// Safely imports Scoreboard & Replay Wipe presets from any Sider or CPK scoreboard ZIP archive.
    /// Automatically strips conflicting menu backgrounds, fonts, 20 Pre-Match icons, and club emblems.
    /// </summary>
    public PresetImportResult ImportScoreboardZip(string modRoot, string zipPath, Action<string>? log = null)
    {
        if (!File.Exists(zipPath))
            throw new FileNotFoundException($"ZIP archive not found: {zipPath}");

        EnsureBuiltInTransitionBackedUp(modRoot);

        var result = new PresetImportResult();
        var sbBuckets = new Dictionary<string, (string Name, string Category, List<ZipArchiveEntry> LicenceFiles, List<ZipArchiveEntry> FadeFiles)>(StringComparer.OrdinalIgnoreCase);

        using var archive = ZipFile.OpenRead(zipPath);
        foreach (var entry in archive.Entries)
        {
            if (entry.FullName.EndsWith('/') || entry.Length == 0) continue;
            string norm = entry.FullName.Replace('\\', '/');

            // Detect group path: either ".../Scoreboards/<Region>/<League>/common/..." or flat ".../common/..."
            int commonIdx = norm.IndexOf("common/", StringComparison.OrdinalIgnoreCase);
            if (commonIdx < 0)
            {
                result.BlockedConflictFiles++;
                continue;
            }

            string innerRel = norm[commonIdx..];
            string prefix = norm[..commonIdx].Trim('/');
            string[] segs = prefix.Split('/', StringSplitOptions.RemoveEmptyEntries);

            string groupName = segs.Length >= 1 ? segs[^1] : Path.GetFileNameWithoutExtension(zipPath);
            string groupCat = segs.Length >= 2 && !segs[^2].Equals("Scoreboards", StringComparison.OrdinalIgnoreCase)
                ? segs[^2]
                : "Imported";
            string groupId = MakeSlug($"{groupCat}_{groupName}");

            bool isAllowedLicence = innerRel.StartsWith("common/menu/licence/", StringComparison.OrdinalIgnoreCase)
                && AllowedLicenceFiles.Contains(Path.GetFileName(innerRel));
            bool isAllowedFade = innerRel.StartsWith("common/menu/fade/", StringComparison.OrdinalIgnoreCase)
                && innerRel.EndsWith(".usm", StringComparison.OrdinalIgnoreCase);

            if (!isAllowedLicence && !isAllowedFade)
            {
                result.BlockedConflictFiles++;
                continue;
            }

            if (!sbBuckets.TryGetValue(groupId, out var bucket))
            {
                bucket = (groupName, groupCat, new List<ZipArchiveEntry>(), new List<ZipArchiveEntry>());
                sbBuckets[groupId] = bucket;
            }

            if (isAllowedLicence) bucket.LicenceFiles.Add(entry);
            if (isAllowedFade) bucket.FadeFiles.Add(entry);
        }

        // Track SHA256 fingerprints of existing scoreboards on disk so exact binary duplicates (e.g. UCL Final == UCL) are skipped!
        var existingFingerprints = CollectExistingScoreboardFingerprints(modRoot);

        foreach (var (id, b) in sbBuckets.OrderBy(k => k.Key, StringComparer.OrdinalIgnoreCase))
        {
            string accent = GuessLeagueAccent(b.Name);

            // 1) Save Scoreboard preset if it contains game2dPes.bin (and isn't a 100% binary duplicate!)
            if (b.LicenceFiles.Any(e => Path.GetFileName(e.FullName).Equals("game2dPes.bin", StringComparison.OrdinalIgnoreCase)))
            {
                string fp = ComputeZipBucketFingerprint(b.LicenceFiles);
                if (existingFingerprints.TryGetValue(fp, out string? existingId)
                    && !existingId.Equals(id, StringComparison.OrdinalIgnoreCase))
                {
                    result.BlockedConflictFiles += b.LicenceFiles.Count;
                    log?.Invoke($"[Preset Import] Skipped duplicate scoreboard '{b.Name}' (100% identical to '{existingId}').");
                }
                else
                {
                    string sbDir = Path.Combine(GetScoreboardsRoot(modRoot), id);
                    string licOut = Path.Combine(sbDir, "licence");
                    Directory.CreateDirectory(licOut);

                    foreach (var e in b.LicenceFiles)
                    {
                        string fn = Path.GetFileName(e.FullName);
                        string dest = Path.Combine(licOut, fn);
                        using var src = e.Open();
                        using var dst = File.Create(dest);
                        src.CopyTo(dst);
                    }

                    SaveMetadata(sbDir, new PresetMetadata { Id = id, Name = b.Name, Category = b.Category, AccentHex = accent });
                    existingFingerprints[fp] = id;
                    result.ScoreboardsImported++;
                    result.ImportedNames.Add(b.Name);
                    log?.Invoke($"[Preset Import] Scoreboard: {b.Name} ({b.LicenceFiles.Count} clean broadcast bins)");
                }
            }

            // 2) Save Replay Wipe transition preset if it has a valid CRID WEPESwipe_hd.usm
            var mainWipe = b.FadeFiles.FirstOrDefault(e => Path.GetFileName(e.FullName).Equals("WEPESwipe_hd.usm", StringComparison.OrdinalIgnoreCase));
            if (mainWipe is not null && IsValidCridUsm(mainWipe))
            {
                string trDir = Path.Combine(GetTransitionsRoot(modRoot), id);
                Directory.CreateDirectory(trDir);
                foreach (var fe in b.FadeFiles)
                {
                    if (!IsValidCridUsm(fe)) continue;
                    string dest = Path.Combine(trDir, Path.GetFileName(fe.FullName));
                    using var src = fe.Open();
                    using var dst = File.Create(dest);
                    src.CopyTo(dst);
                }
                SaveMetadata(trDir, new PresetMetadata { Id = id, Name = $"{b.Name} Wipe", Category = b.Category, AccentHex = accent });
                result.TransitionsImported++;
                log?.Invoke($"[Preset Import] Transition: {b.Name} Wipe (valid CRID .usm)");
            }
        }

        log?.Invoke($"[Preset Import] Done: {result.ScoreboardsImported} scoreboards, {result.TransitionsImported} transitions imported ({result.BlockedConflictFiles} conflicting BG/font/emblem/sider files safely skipped).");
        return result;
    }

    public void ApplyExternalScoreboardToLive(string modRoot, string presetId, Action<string>? log = null)
    {
        string licSrcDir = Path.Combine(GetScoreboardsRoot(modRoot), presetId, "licence");
        if (!Directory.Exists(licSrcDir))
            throw new DirectoryNotFoundException($"Scoreboard preset '{presetId}' not found.");

        string liveLicDir = Path.Combine(modRoot, "workspace", "staging", "common", "menu", "licence");
        Directory.CreateDirectory(liveLicDir);

        // Clean leftover league-specific UCL/EngF bins from previous preset switches
        CleanExtraLeagueLicenceBins(liveLicDir);

        int copied = 0;
        foreach (string src in Directory.GetFiles(licSrcDir, "*.bin"))
        {
            string fn = Path.GetFileName(src);
            if (!AllowedLicenceFiles.Contains(fn)) continue;
            File.Copy(src, Path.Combine(liveLicDir, fn), overwrite: true);
            copied++;
        }
        log?.Invoke($"[Preset] Applied Scoreboard '{presetId}' ({copied} broadcast files -> common/menu/licence/)");
    }

    public void CleanExtraLeagueLicenceBins(string liveLicDir)
    {
        if (!Directory.Exists(liveLicDir)) return;
        foreach (string fn in OptionalExtraLicenceFilesToCleanOnFcReset)
        {
            string p = Path.Combine(liveLicDir, fn);
            if (File.Exists(p)) File.Delete(p);
        }
    }

    private static readonly string[] NonRecompiledBroadcastBins =
    [
        "game2dPes_plate.bin",
        "game2dPes_plateLite.bin",
        "game2dPesCompeWinner.bin",
        "resultTeamRecordPes.bin"
    ];

    /// <summary>
    /// Restores the 4 vanilla PES 2017 broadcast bins that are NOT recompiled from textures by build_mod_bins.ps1
    /// and cleans leftover UCL/EngF bins from external scoreboard presets so switching back to Football Club Official
    /// never crashes straighten_broadcast_ge2d.js / patch_broadcast_layouts.js on non-WESYS external binaries.
    /// </summary>
    public void RestoreOfficialVanillaLicenceTemplates(string modRoot, Action<string>? log = null)
    {
        string liveLicDir = Path.Combine(modRoot, "workspace", "staging", "common", "menu", "licence");
        Directory.CreateDirectory(liveLicDir);
        CleanExtraLeagueLicenceBins(liveLicDir);

        string mdLicDir = Path.Combine(modRoot, "workspace", "vanilla_backup", "matchday_overhaul", "common", "menu", "licence");
        string bkpLicDir = Path.Combine(modRoot, "workspace", "vanilla_backup", "common", "menu", "licence");
        int restored = 0;
        foreach (string fn in NonRecompiledBroadcastBins)
        {
            string src = Path.Combine(mdLicDir, fn);
            if (!File.Exists(src)) src = Path.Combine(bkpLicDir, fn);
            if (!File.Exists(src)) continue;
            File.Copy(src, Path.Combine(liveLicDir, fn), overwrite: true);
            restored++;
        }
        if (restored > 0)
            log?.Invoke($"[Preset] Restored {restored} vanilla official broadcast layout bins before Football Club compile.");
    }

    /// <summary>
    /// Imports a standalone CRID .usm file directly into assets/presets/transitions/<slug>/WEPESwipe_hd.usm.
    /// Returns the created preset ID.
    /// </summary>
    public string ImportCustomTransitionUsm(string modRoot, string usmPath, string? displayName = null)
    {
        if (!File.Exists(usmPath))
            throw new FileNotFoundException($"USM file not found: {usmPath}");

        byte[] hdr = new byte[4];
        using (var fs = File.OpenRead(usmPath))
        {
            if (fs.Read(hdr, 0, 4) < 4 || Encoding.ASCII.GetString(hdr) != "CRID")
                throw new InvalidDataException("Selected .usm file is not a valid CRI Sofdec2 (CRID) video.");
        }

        string cleanName = string.IsNullOrWhiteSpace(displayName)
            ? Path.GetFileNameWithoutExtension(usmPath).Replace('_', ' ').Trim()
            : displayName.Trim();
        if (string.IsNullOrWhiteSpace(cleanName)) cleanName = "Custom Wipe";
        string id = MakeSlug("custom_" + cleanName);
        if (id == "fc_ribbon") id = "custom_wipe";

        string trDir = Path.Combine(GetTransitionsRoot(modRoot), id);
        Directory.CreateDirectory(trDir);
        string dest = Path.Combine(trDir, "WEPESwipe_hd.usm");
        File.Copy(usmPath, dest, overwrite: true);
        string prevCache = Path.Combine(trDir, "preview_wipe.png");
        if (File.Exists(prevCache)) File.Delete(prevCache);

        SaveMetadata(trDir, new PresetMetadata
        {
            Id = id,
            Name = cleanName.EndsWith("Wipe", StringComparison.OrdinalIgnoreCase) ? cleanName : $"{cleanName} Wipe",
            Category = "Custom",
            AccentHex = "#14D8E8"
        });
        return id;
    }

    public (string Id, string DestUsmPath, string PresetDir) PrepareCustomTransitionTarget(string modRoot, string sourceFilePath)
    {
        string cleanName = Path.GetFileNameWithoutExtension(sourceFilePath).Replace('_', ' ').Trim();
        if (string.IsNullOrWhiteSpace(cleanName)) cleanName = "Custom Wipe";
        string id = MakeSlug("custom_" + cleanName);
        if (id == "fc_ribbon") id = "custom_wipe";
        string trDir = Path.Combine(GetTransitionsRoot(modRoot), id);
        Directory.CreateDirectory(trDir);
        string dest = Path.Combine(trDir, "WEPESwipe_hd.usm");
        string prevCache = Path.Combine(trDir, "preview_wipe.png");
        if (File.Exists(prevCache)) File.Delete(prevCache);
        SaveMetadata(trDir, new PresetMetadata
        {
            Id = id,
            Name = cleanName.EndsWith("Wipe", StringComparison.OrdinalIgnoreCase) ? cleanName : $"{cleanName} Wipe",
            Category = "Custom",
            AccentHex = "#14D8E8"
        });
        return (id, dest, trDir);
    }

    public void ApplyTransitionToLive(string modRoot, string presetId, Action<string>? log = null)
    {
        EnsureBuiltInTransitionBackedUp(modRoot);

        string trDir = Path.Combine(GetTransitionsRoot(modRoot), presetId);
        string srcWipe = Path.Combine(trDir, "WEPESwipe_hd.usm");
        if (!File.Exists(srcWipe))
            throw new FileNotFoundException($"Transition preset '{presetId}' missing WEPESwipe_hd.usm.");

        string liveFadeDir = Path.Combine(modRoot, "workspace", "staging", "common", "menu", "fade");
        Directory.CreateDirectory(liveFadeDir);
        File.Copy(srcWipe, Path.Combine(liveFadeDir, "WEPESwipe_hd.usm"), overwrite: true);

        // Optional companion UCLwipe_hd.usm if present in this preset; remove stale one if not
        string srcUcl = Path.Combine(trDir, "UCLwipe_hd.usm");
        string dstUcl = Path.Combine(liveFadeDir, "UCLwipe_hd.usm");
        if (File.Exists(srcUcl))
            File.Copy(srcUcl, dstUcl, overwrite: true);
        else if (File.Exists(dstUcl))
            File.Delete(dstUcl);

        log?.Invoke($"[Preset] Applied In-Game Transition '{presetId}' -> common/menu/fade/WEPESwipe_hd.usm");
    }

    /// <summary>
    /// Safely deletes an imported Broadcast Pack (and its orphaned exact-match transition wipe if unused).
    /// Built-in Official Football Club presets can never be deleted.
    /// </summary>
    public bool DeleteScoreboardPreset(string modRoot, string presetId, Action<string>? log = null)
    {
        if (string.IsNullOrWhiteSpace(presetId) || presetId.Equals("fc_stacked", StringComparison.OrdinalIgnoreCase))
            return false;

        string sbDir = Path.Combine(GetScoreboardsRoot(modRoot), presetId);
        if (!Directory.Exists(sbDir)) return false;

        Directory.Delete(sbDir, recursive: true);
        log?.Invoke($"[Preset] Deleted imported scoreboard preset '{presetId}'.");

        // Remove exact-match non-built-in transition wipe if no other remaining scoreboard pairs with it
        if (!presetId.Equals("fc_ribbon", StringComparison.OrdinalIgnoreCase))
        {
            string trDir = Path.Combine(GetTransitionsRoot(modRoot), presetId);
            if (Directory.Exists(trDir))
            {
                var remaining = ListScoreboardPresets(modRoot);
                bool stillUsed = remaining.Any(s => s.PairedTransitionId.Equals(presetId, StringComparison.OrdinalIgnoreCase));
                if (!stillUsed)
                {
                    Directory.Delete(trDir, recursive: true);
                    log?.Invoke($"[Preset] Cleaned orphaned transition preset '{presetId}'.");
                }
            }
        }
        return true;
    }

    private Dictionary<string, string> CollectExistingScoreboardFingerprints(string modRoot)
    {
        var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        string root = GetScoreboardsRoot(modRoot);
        if (!Directory.Exists(root)) return map;

        foreach (string dir in Directory.GetDirectories(root))
        {
            string id = Path.GetFileName(dir);
            string licDir = Path.Combine(dir, "licence");
            if (!Directory.Exists(licDir)) continue;
            string[] bins = Directory.GetFiles(licDir, "*.bin")
                .OrderBy(f => Path.GetFileName(f), StringComparer.OrdinalIgnoreCase)
                .ToArray();
            if (bins.Length == 0) continue;

            using var sha = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
            foreach (string f in bins)
            {
                sha.AppendData(Encoding.UTF8.GetBytes(Path.GetFileName(f).ToLowerInvariant()));
                sha.AppendData(File.ReadAllBytes(f));
            }
            string fp = Convert.ToHexString(sha.GetHashAndReset());
            map.TryAdd(fp, id);
        }
        return map;
    }

    private static string ComputeZipBucketFingerprint(List<ZipArchiveEntry> entries)
    {
        using var sha = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        foreach (var e in entries.OrderBy(x => Path.GetFileName(x.FullName), StringComparer.OrdinalIgnoreCase))
        {
            sha.AppendData(Encoding.UTF8.GetBytes(Path.GetFileName(e.FullName).ToLowerInvariant()));
            using var s = e.Open();
            using var ms = new MemoryStream();
            s.CopyTo(ms);
            sha.AppendData(ms.ToArray());
        }
        return Convert.ToHexString(sha.GetHashAndReset());
    }

    private static bool IsValidCridUsm(ZipArchiveEntry entry)
    {
        try
        {
            using var s = entry.Open();
            Span<byte> hdr = stackalloc byte[4];
            if (s.Read(hdr) < 4) return false;
            return Encoding.ASCII.GetString(hdr) == "CRID";
        }
        catch { return false; }
    }

    private static PresetMetadata LoadMetadata(string dir, string fallbackId)
    {
        string p = Path.Combine(dir, "preset.json");
        if (File.Exists(p))
        {
            try
            {
                var m = JsonSerializer.Deserialize<PresetMetadata>(File.ReadAllText(p), JsonOpts);
                if (m is not null && !string.IsNullOrWhiteSpace(m.Name)) return m;
            }
            catch { }
        }
        return new PresetMetadata { Id = fallbackId, Name = fallbackId.Replace('_', ' '), Category = "Imported" };
    }

    private static void SaveMetadata(string dir, PresetMetadata meta)
    {
        File.WriteAllText(Path.Combine(dir, "preset.json"), JsonSerializer.Serialize(meta, JsonOpts));
    }

    private static string MakeSlug(string raw)
    {
        string s = SlugRegex().Replace(raw.ToLowerInvariant(), "_").Trim('_');
        return string.IsNullOrEmpty(s) ? "preset" : s;
    }

    private static string GuessLeagueAccent(string name)
    {
        string n = name.ToLowerInvariant();
        if (n.Contains("premier")) return "#9333EA";
        if (n.Contains("laliga")) return "#EF4444";
        if (n.Contains("serie")) return "#3B82F6";
        if (n.Contains("bundesliga")) return "#DC2626";
        if (n.Contains("ligue")) return "#0EA5E9";
        if (n.Contains("champions")) return "#2563EB";
        if (n.Contains("super league") || n.Contains("piala")) return "#10B981";
        return "#A1A1AA";
    }
}
