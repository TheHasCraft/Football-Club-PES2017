using System.Diagnostics;
using FootballClubStudio.Core.Binary;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

/// <summary>
/// Fixed & Hardened Smart Incremental Build + Full 11-Step Pipeline Orchestrator.
/// Fixes v1.0 bugs:
///  - Broadcast Smart Build now runs full chain (compose pkgA -> build_mod_bins -> patch_font_colors -> straighten_broadcast_ge2d -> patch_fc_stacked_scoreboard -> patch_broadcast_layouts)
///  - Supports external Scoreboard & Transition Wipe presets via PresetLibraryService (100% Pure-CPK)
///  - Supports Custom Hex themes (`FC_Custom`) seamlessly across Smart & Full Builds
///  - Re-runs `patch_font_colors.js` after `build_mod_bins.ps1` for PlayerCard & CoreArtwork
/// </summary>
public sealed class BuildOrchestratorService
{
    private readonly PresetLibraryService _presetSvc = new();

    public async Task<BuildResult> RunBuildAsync(
        string modRoot,
        string gameInstallDir,
        ThemeConfig themeConfig,
        BuildRequest request,
        IProgress<BuildProgressUpdate> progress,
        CancellationToken ct = default)
    {
        var sw = Stopwatch.StartNew();
        try
        {
            string liveDir = WorkspacePaths.StagingDir(modRoot);
            string outCpk = WorkspacePaths.OutputCpkPath(modRoot);
            string dataDir = Path.Combine(gameInstallDir, "Data");
            string downloadDir = Path.Combine(gameInstallDir, "download");

            bool isExternalScoreboard = !string.Equals(request.ScoreboardPresetId, "fc_stacked", StringComparison.OrdinalIgnoreCase);

            bool hasStagingReady = Directory.Exists(liveDir)
                && File.Exists(Path.Combine(liveDir, "common", "menu", "general", "titlePressStart.bin"));

            // FAST PATH 1: Pure C# Native ONLY (Strings/Title + Transition Wipe + External Scoreboard + CPK Pack) — ~2–4s!
            DirtyAssetFlags nativeOnlyMask = DirtyAssetFlags.StringsAndTitle | DirtyAssetFlags.TransitionWipe | (isExternalScoreboard ? DirtyAssetFlags.BroadcastScoreboard : DirtyAssetFlags.None);
            bool canUseNativeOnlyFastPath =
                hasStagingReady
                && !request.ForceFullRebuild
                && !request.RebuildVideos
                && !request.GeneratePreview
                && (request.DirtyFlags & ~nativeOnlyMask) == DirtyAssetFlags.None;

            if (canUseNativeOnlyFastPath)
            {
                Report(progress, 15, "Fast Native Build", "Running native C# fast pipeline...");
                await Task.Run(() =>
                {
                    ct.ThrowIfCancellationRequested();

                    if (isExternalScoreboard && request.DirtyFlags.HasFlag(DirtyAssetFlags.BroadcastScoreboard))
                    {
                        _presetSvc.ApplyExternalScoreboardToLive(modRoot, request.ScoreboardPresetId,
                            msg => Report(progress, 28, "Applying Scoreboard Preset", msg));
                    }

                    if (request.DirtyFlags.HasFlag(DirtyAssetFlags.TransitionWipe))
                    {
                        _presetSvc.ApplyTransitionToLive(modRoot, request.TransitionPresetId,
                            msg => Report(progress, 40, "Applying Transition Preset", msg));
                    }

                    AllStrPatcher.PatchBothEnglishPacks(modRoot, dataDir, themeConfig.Brand,
                        msg => Report(progress, 55, "Updating Game Strings", msg));

                    string tpsBin = Path.Combine(liveDir, "common", "menu", "general", "titlePressStart.bin");
                    TitlePressStartPatcher.PatchTitleVersionVisibility(tpsBin, themeConfig.Brand.HideTitleVersion,
                        msg => Report(progress, 68, "Updating Title Screen", msg));

                    var summary = CpkArchive.PackAndVerify(liveDir, outCpk,
                        msg => Report(progress, 88, "Packing Archive", msg));

                    if (request.DeployToGame && Directory.Exists(gameInstallDir))
                    {
                        DeployCpkWithGuard(outCpk, downloadDir, msg => Report(progress, 96, "Deploying", msg));
                    }

                    sw.Stop();
                    Report(progress, 100, "Complete", $"Build completed in {sw.Elapsed.TotalSeconds:0.0}s ({summary.FileCount} files, {summary.TotalBytes / 1024.0 / 1024.0:0.00} MB).", isSuccess: true);
                }, ct);

                var fi = new FileInfo(outCpk);
                return new BuildResult
                {
                    Success = true,
                    Summary = $"Build completed in {sw.Elapsed.TotalSeconds:0.0}s",
                    Elapsed = sw.Elapsed,
                    PackedFileCount = Directory.GetFiles(liveDir, "*", SearchOption.AllDirectories).Length,
                    PackedCpkBytes = fi.Exists ? fi.Length : 0,
                    UsedNativeFastPath = true
                };
            }

            // FAST PATH 2: Targeted Smart Incremental Rebuild (bug-free full patch chain per modified domain!)
            bool isTargetedSmart =
                hasStagingReady
                && !request.ForceFullRebuild
                && !request.DirtyFlags.HasFlag(DirtyAssetFlags.FullRebuild)
                && !request.DirtyFlags.HasFlag(DirtyAssetFlags.ThemeColors)
                && !request.RebuildVideos
                && !request.GeneratePreview;

            if (isTargetedSmart)
            {
                Report(progress, 5, "Smart Build", $"Building modified modules: {request.DirtyFlags}");
                bool needsFontColorRepatch = false;

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.MenuTiles))
                {
                    Report(progress, 15, "Composing Menu Tiles", "Rendering 41 menu tiles with focal-point overrides...");
                    await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\compose_fc_tiles.ps1", modRoot, gameInstallDir, request.ThemePreset, progress, 25, ct);
                    await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter topModeSelectDMMTile", modRoot, gameInstallDir, request.ThemePreset, progress, 40, ct);
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.CoreArtwork))
                {
                    var filters = request.CoreArtworkBinFilters.Where(f => !string.IsNullOrWhiteSpace(f)).Distinct().ToList();
                    if (filters.Count == 0)
                    {
                        await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1", modRoot, gameInstallDir, request.ThemePreset, progress, 48, ct);
                    }
                    else
                    {
                        foreach (string flt in filters)
                        {
                            await RunToolAsync("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter {flt}", modRoot, gameInstallDir, request.ThemePreset, progress, 48, ct);
                        }
                    }
                    needsFontColorRepatch = true;
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.PlayerCard))
                {
                    Report(progress, 52, "Compiling Player Card", "Updating Ultimate Shield artwork...");
                    await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\compose_fc_hud_pkgB.ps1", modRoot, gameInstallDir, request.ThemePreset, progress, 56, ct);
                    await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter cmnPlayer", modRoot, gameInstallDir, request.ThemePreset, progress, 62, ct);
                    needsFontColorRepatch = true;
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.MatchBalls))
                {
                    Report(progress, 54, "Compiling Match Balls", "Compiling 3D match balls & 2D menu thumbnails...");
                    await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\compose_fc_3d_pkgD.ps1 -BallsOnly", modRoot, gameInstallDir, request.ThemePreset, progress, 64, ct);
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.BroadcastScoreboard))
                {
                    if (isExternalScoreboard)
                    {
                        _presetSvc.ApplyExternalScoreboardToLive(modRoot, request.ScoreboardPresetId,
                            msg => Report(progress, 66, "Applying Scoreboard Preset", msg));
                    }
                    else
                    {
                        _presetSvc.RestoreOfficialVanillaLicenceTemplates(modRoot,
                            msg => Report(progress, 57, "Restoring Official Broadcast", msg));
                        Report(progress, 58, "Compiling Broadcast", $"Building Football Club Broadcast (Live TV: {request.TvBug})...");
                        await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\fc_brand_logo.ps1", modRoot, gameInstallDir, request.ThemePreset, progress, 60, ct);
                        await RunToolAsync("powershell.exe", $"-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\compose_fc_broadcast_pkgA.ps1 -TvBug {request.TvBug} -ThemePreset {request.ThemePreset}", modRoot, gameInstallDir, request.ThemePreset, progress, 63, ct);
                        await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter licence", modRoot, gameInstallDir, request.ThemePreset, progress, 67, ct);
                        await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter resultTimeline", modRoot, gameInstallDir, request.ThemePreset, progress, 69, ct);
                        await RunToolAsync("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File .\\pipeline\\build_mod_bins.ps1 -Filter resultPlayerStats", modRoot, gameInstallDir, request.ThemePreset, progress, 71, ct);
                        needsFontColorRepatch = true;
                    }
                }

                // FIX BUG #1 & #3: Re-apply AFP FontColor + GE2D Fills + Straightening + Broadcast Layout + PlayerCard Layout whenever bins were recompiled!
                if (needsFontColorRepatch)
                {
                    Report(progress, 73, "Patching UI Colors", "Restoring theme colors across compiled bins...");
                    await RunToolAsync("node", ".\\pipeline\\patch_font_colors.js", modRoot, gameInstallDir, request.ThemePreset, progress, 75, ct);
                    await RunToolAsync("node", ".\\pipeline\\patch_dmm_tabs.js", modRoot, gameInstallDir, request.ThemePreset, progress, 76, ct);
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.BroadcastScoreboard) && !isExternalScoreboard)
                {
                    await RunToolAsync("node", ".\\pipeline\\straighten_broadcast_ge2d.js", modRoot, gameInstallDir, request.ThemePreset, progress, 78, ct);
                    await RunToolAsync("node", $".\\pipeline\\patch_fc_stacked_scoreboard.js --tv-bug {request.TvBug}", modRoot, gameInstallDir, request.ThemePreset, progress, 80, ct);
                    await RunToolAsync("node", ".\\pipeline\\patch_broadcast_layouts.js", modRoot, gameInstallDir, request.ThemePreset, progress, 82, ct);
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.PlayerCard))
                {
                    await RunToolAsync("node", ".\\pipeline\\patch_fc_player_card.js", modRoot, gameInstallDir, request.ThemePreset, progress, 83, ct);
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.TransitionWipe))
                {
                    _presetSvc.ApplyTransitionToLive(modRoot, request.TransitionPresetId,
                        msg => Report(progress, 84, "Applying Transition Preset", msg));
                }

                if (request.DirtyFlags.HasFlag(DirtyAssetFlags.MenuSfx))
                {
                    string sfxPath = Path.Combine(liveDir, "common", "sound", "menu", "acb", "SE_System.acb");
                    bool isVanilla = request.SkipMenuSfx || string.Equals(request.SfxProfile, "vanilla", StringComparison.OrdinalIgnoreCase);
                    if (isVanilla)
                    {
                        if (File.Exists(sfxPath)) File.Delete(sfxPath);
                        Report(progress, 85, "Menu Audio", "Switched to vanilla PES 2017 menu audio.");
                    }
                    else
                    {
                        string prof = string.IsNullOrWhiteSpace(request.SfxProfile) ? "pes2006" : request.SfxProfile;
                        await RunToolAsync("node", $".\\pipeline\\build_menu_sfx_acb.js --profile {prof}", modRoot, gameInstallDir, request.ThemePreset, progress, 85, ct);
                    }
                }

                await Task.Run(() =>
                {
                    AllStrPatcher.PatchBothEnglishPacks(modRoot, dataDir, themeConfig.Brand, msg => Report(progress, 88, "Updating Strings", msg));
                    string tpsBin = Path.Combine(liveDir, "common", "menu", "general", "titlePressStart.bin");
                    TitlePressStartPatcher.PatchTitleVersionVisibility(tpsBin, themeConfig.Brand.HideTitleVersion, msg => Report(progress, 90, "Updating Title Screen", msg));
                    var summary = CpkArchive.PackAndVerify(liveDir, outCpk, msg => Report(progress, 95, "Packing Archive", msg));
                    if (request.DeployToGame && Directory.Exists(gameInstallDir))
                    {
                        DeployCpkWithGuard(outCpk, downloadDir, msg => Report(progress, 98, "Deploying", msg));
                    }
                    sw.Stop();
                    Report(progress, 100, "Complete", $"Smart Build completed in {sw.Elapsed.TotalSeconds:0.0}s ({summary.FileCount} files).", isSuccess: true);
                }, ct);

                var fi = new FileInfo(outCpk);
                return new BuildResult
                {
                    Success = true,
                    Summary = $"Smart Build completed in {sw.Elapsed.TotalSeconds:0.0}s",
                    Elapsed = sw.Elapsed,
                    PackedFileCount = Directory.GetFiles(liveDir, "*", SearchOption.AllDirectories).Length,
                    PackedCpkBytes = fi.Exists ? fi.Length : 0,
                    UsedNativeFastPath = true
                };
            }

            // FULL 11-STEP PIPELINE (`tools\build_all.ps1`)
            bool reApplyExternalPostBuild = isExternalScoreboard || !string.Equals(request.TransitionPresetId, "fc_ribbon", StringComparison.OrdinalIgnoreCase);

            var argsList = new List<string> { "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ".\\pipeline\\build_all.ps1" };
            if (!string.IsNullOrWhiteSpace(request.ThemePreset))
                argsList.AddRange(["-ThemePreset", request.ThemePreset]);
            if (!string.IsNullOrWhiteSpace(request.TvBug))
                argsList.AddRange(["-TvBug", request.TvBug]);
            if (request.SkipMenuSfx) argsList.Add("-SkipMenuSfx");
            if (request.RebuildVideos) argsList.Add("-RebuildVideos");
            if (request.GeneratePreview) argsList.Add("-Preview");
            if (!request.DeployToGame || reApplyExternalPostBuild) argsList.Add("-NoDeploy");

            Report(progress, 5, "Full Rebuild", "Running complete 11-stage rebuild...");
            await RunToolAsync("powershell.exe", string.Join(' ', argsList), modRoot, gameInstallDir, request.ThemePreset, progress, 90, ct);

            // Re-apply external scoreboard/transition presets on top of full build if selected, then repack natively
            if (reApplyExternalPostBuild)
            {
                await Task.Run(() =>
                {
                    if (isExternalScoreboard)
                        _presetSvc.ApplyExternalScoreboardToLive(modRoot, request.ScoreboardPresetId, msg => Report(progress, 92, "Applying Scoreboard Preset", msg));
                    if (!string.Equals(request.TransitionPresetId, "fc_ribbon", StringComparison.OrdinalIgnoreCase))
                        _presetSvc.ApplyTransitionToLive(modRoot, request.TransitionPresetId, msg => Report(progress, 94, "Applying Transition Preset", msg));
                    CpkArchive.PackAndVerify(liveDir, outCpk, msg => Report(progress, 97, "Packing Archive", msg));
                    if (request.DeployToGame && Directory.Exists(gameInstallDir))
                        DeployCpkWithGuard(outCpk, downloadDir, msg => Report(progress, 99, "Deploying", msg));
                }, ct);
            }

            sw.Stop();
            var fullFi = new FileInfo(outCpk);
            Report(progress, 100, "Complete", $"Full rebuild completed in {sw.Elapsed.TotalSeconds:0.0}s.", isSuccess: true);
            return new BuildResult
            {
                Success = true,
                Summary = $"Full rebuild completed in {sw.Elapsed.TotalSeconds:0.0}s",
                Elapsed = sw.Elapsed,
                PackedFileCount = Directory.GetFiles(liveDir, "*", SearchOption.AllDirectories).Length,
                PackedCpkBytes = fullFi.Exists ? fullFi.Length : 0,
                UsedNativeFastPath = false
            };
        }
        catch (OperationCanceledException)
        {
            sw.Stop();
            Report(progress, 0, "Cancelled", "Build cancelled.", isError: true);
            return new BuildResult { Success = false, Summary = "Build cancelled.", Elapsed = sw.Elapsed };
        }
        catch (Exception ex)
        {
            sw.Stop();
            Report(progress, 0, "Error", ex.Message, isError: true);
            return new BuildResult { Success = false, Summary = ex.Message, Elapsed = sw.Elapsed };
        }
    }

    public async Task<BuildResult> CompileSingleVideoAsync(
        string modRoot,
        string gameInstallDir,
        string inputMp4Path,
        string target,
        double startSec,
        double durationSec,
        string bitrate,
        bool noAudio,
        bool repackAndDeploy,
        IProgress<BuildProgressUpdate> progress,
        CancellationToken ct = default)
    {
        var sw = Stopwatch.StartNew();
        try
        {
            var args = new List<string>
            {
                ".\\pipeline\\build_intro_usm.js",
                "--input", $"\"{inputMp4Path}\"",
                "--target", target,
                "--bitrate", bitrate
            };
            if (startSec > 0.05) args.AddRange(["--start", startSec.ToString("0.##", System.Globalization.CultureInfo.InvariantCulture)]);
            if (durationSec > 0.5) args.AddRange(["--duration", durationSec.ToString("0.##", System.Globalization.CultureInfo.InvariantCulture)]);
            if (noAudio) args.Add("--no-audio");

            Report(progress, 15, "Encoding Video", $"Encoding {Path.GetFileName(inputMp4Path)}...");
            await RunToolAsync("node", string.Join(' ', args), modRoot, gameInstallDir, "", progress, 75, ct);

            if (repackAndDeploy)
            {
                string liveDir = WorkspacePaths.StagingDir(modRoot);
                string outCpk = WorkspacePaths.OutputCpkPath(modRoot);
                string downloadDir = Path.Combine(gameInstallDir, "download");
                await Task.Run(() =>
                {
                    CpkArchive.PackAndVerify(liveDir, outCpk, msg => Report(progress, 92, "Packing Archive", msg));
                    if (Directory.Exists(gameInstallDir))
                        DeployCpkWithGuard(outCpk, downloadDir, msg => Report(progress, 98, "Deploying", msg));
                }, ct);
            }

            sw.Stop();
            Report(progress, 100, "Complete", $"Video compiled in {sw.Elapsed.TotalSeconds:0.0}s.", isSuccess: true);
            return new BuildResult { Success = true, Summary = $"Video compiled in {sw.Elapsed.TotalSeconds:0.0}s", Elapsed = sw.Elapsed };
        }
        catch (Exception ex)
        {
            sw.Stop();
            Report(progress, 0, "Error", ex.Message, isError: true);
            return new BuildResult { Success = false, Summary = ex.Message, Elapsed = sw.Elapsed };
        }
    }

    private static void DeployCpkWithGuard(string outCpk, string downloadDir, Action<string> log)
    {
        Directory.CreateDirectory(downloadDir);
        string dest = Path.Combine(downloadDir, "FootballClub_UI_Mod.cpk");
        File.Copy(outCpk, dest, overwrite: true);
        log($"Deployed -> {dest}");

        // Clean up any legacy pre-v1.0 z_FootballClub_UI_Mod.cpk so duplicate CPKs never coexist
        string legacyDest = Path.Combine(downloadDir, "z_FootballClub_UI_Mod.cpk");
        if (File.Exists(legacyDest))
        {
            try { File.Delete(legacyDest); } catch { }
        }

        var (_, _, health) = DpFileListBinary.ReadFromDownloadFolder(downloadDir);
        if (!health.IsOurModRegistered)
            log("[WARN] FootballClub_UI_Mod.cpk is not enabled in DpFileList.bin yet. Open Deploy & Load Order to register.");
        else if (!health.IsOurModAtBottom)
            log($"[WARN] FootballClub_UI_Mod.cpk is at #{health.OurModPosition}/{health.TotalActiveCpks}. Use Auto-Fix Order to move it to bottom.");
        else
            log($"Load order verified: position #{health.OurModPosition}/{health.TotalActiveCpks} (highest priority).");
    }

    private static async Task RunToolAsync(
        string exe,
        string arguments,
        string modRoot,
        string gameInstallDir,
        string themePreset,
        IProgress<BuildProgressUpdate> progress,
        int targetPct,
        CancellationToken ct)
    {
        var psi = new ProcessStartInfo
        {
            FileName = exe,
            Arguments = arguments,
            WorkingDirectory = modRoot,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            UseShellExecute = false,
            CreateNoWindow = true
        };
        psi.Environment["PES2017_DATA_DIR"] = Path.Combine(gameInstallDir, "Data");
        psi.Environment["PES2017_DOWNLOAD_DIR"] = Path.Combine(gameInstallDir, "download");
        if (!string.IsNullOrWhiteSpace(themePreset))
            psi.Environment["PES2017_THEME_PRESET"] = themePreset;

        using var proc = new Process { StartInfo = psi, EnableRaisingEvents = true };
        var logLock = new object();
        var stderrLines = new List<string>();
        var recentStdout = new List<string>();
        var stdoutClosed = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        var stderrClosed = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);

        proc.OutputDataReceived += (_, e) =>
        {
            if (e.Data is null)
            {
                stdoutClosed.TrySetResult(true);
                return;
            }
            if (string.IsNullOrWhiteSpace(e.Data)) return;
            lock (logLock)
            {
                recentStdout.Add(e.Data);
                if (recentStdout.Count > 24) recentStdout.RemoveAt(0);
            }
            int pct = ParseStagePercent(e.Data, targetPct);
            Report(progress, pct, ExtractStageLabel(e.Data), e.Data);
        };
        proc.ErrorDataReceived += (_, e) =>
        {
            if (e.Data is null)
            {
                stderrClosed.TrySetResult(true);
                return;
            }
            if (string.IsNullOrWhiteSpace(e.Data)) return;
            lock (logLock)
            {
                stderrLines.Add(e.Data);
            }
            Report(progress, targetPct, "Error", e.Data, isError: true);
        };

        if (!proc.Start())
            throw new InvalidOperationException($"Failed to start process: {exe}");

        proc.BeginOutputReadLine();
        proc.BeginErrorReadLine();

        using var reg = ct.Register(() =>
        {
            try { if (!proc.HasExited) proc.Kill(entireProcessTree: true); } catch { }
            stdoutClosed.TrySetResult(false);
            stderrClosed.TrySetResult(false);
        });

        await proc.WaitForExitAsync(ct);

        // Drain ALL remaining buffered stdout/stderr lines before checking ExitCode or disposing Process!
        // Without this, the final ~4 KB pipe chunk (including the actual crash error) is dropped on fast exit.
        await Task.WhenAny(Task.WhenAll(stdoutClosed.Task, stderrClosed.Task), Task.Delay(5000, CancellationToken.None));

        if (proc.ExitCode != 0)
        {
            List<string> errSnapshot;
            List<string> outSnapshot;
            lock (logLock)
            {
                errSnapshot = [.. stderrLines];
                outSnapshot = [.. recentStdout];
            }
            string errDetail = SummarizeProcessError(errSnapshot, outSnapshot, proc.ExitCode);
            throw new InvalidOperationException($"{exe} failed ({proc.ExitCode}): {errDetail}");
        }
    }

    private static string SummarizeProcessError(List<string> stderrLines, List<string> recentStdout, int exitCode)
    {
        var meaningful = stderrLines
            .Select(l => l.Trim())
            .Where(l => !string.IsNullOrWhiteSpace(l)
                && !l.StartsWith("at ", StringComparison.Ordinal)
                && !l.StartsWith("Node.js v", StringComparison.Ordinal)
                && !l.StartsWith("+ ", StringComparison.Ordinal)
                && !l.StartsWith("CategoryInfo", StringComparison.OrdinalIgnoreCase)
                && !l.StartsWith("FullyQualifiedErrorId", StringComparison.OrdinalIgnoreCase)
                && l != "^")
            .ToList();

        var primaryError = meaningful.FirstOrDefault(l =>
            l.StartsWith("Error:", StringComparison.OrdinalIgnoreCase)
            || l.Contains("Exception", StringComparison.OrdinalIgnoreCase)
            || l.Contains("failed", StringComparison.OrdinalIgnoreCase));

        if (!string.IsNullOrWhiteSpace(primaryError))
        {
            var tail = meaningful.LastOrDefault();
            if (!string.IsNullOrWhiteSpace(tail) && !string.Equals(tail, primaryError, StringComparison.Ordinal))
                return $"{primaryError} | {tail}";
            return primaryError;
        }

        if (meaningful.Count > 0)
            return string.Join(" | ", meaningful.TakeLast(3));

        if (recentStdout.Count > 0)
            return string.Join(" | ", recentStdout.TakeLast(2));

        return $"Exit code {exitCode}";
    }

    private static int ParseStagePercent(string line, int fallback)
    {
        if (line.StartsWith('[') && line.Contains("/11]"))
        {
            int slash = line.IndexOf('/');
            if (slash > 1 && int.TryParse(line[1..slash], out int step))
                return Math.Clamp(step * 8 + 5, 5, 92);
        }
        return fallback;
    }

    private static string ExtractStageLabel(string line)
    {
        if (line.StartsWith('[') && line.Contains(']'))
        {
            int close = line.IndexOf(']');
            return line[..(close + 1)];
        }
        return "Building...";
    }

    private static void Report(IProgress<BuildProgressUpdate> p, int pct, string stage, string line, bool isError = false, bool isSuccess = false)
    {
        p.Report(new BuildProgressUpdate
        {
            Percent = pct,
            StageLabel = stage,
            LogLine = line,
            IsError = isError,
            IsSuccess = isSuccess
        });
    }
}
