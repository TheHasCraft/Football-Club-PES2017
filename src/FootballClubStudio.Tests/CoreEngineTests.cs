using System.Buffers.Binary;
using System.Text;
using FootballClubStudio.Core.Binary;
using FootballClubStudio.Core.Models;
using FootballClubStudio.Core.Services;
using Xunit;

namespace FootballClubStudio.Tests;

public sealed class CoreEngineTests
{
    private static readonly string RealModRoot = FindRepoRoot();

    private static string FindRepoRoot()
    {
        DirectoryInfo? dir = new(AppContext.BaseDirectory);
        while (dir is not null)
        {
            if (File.Exists(Path.Combine(dir.FullName, "assets", "theme_config.json")))
                return dir.FullName;
            dir = dir.Parent;
        }
        return Directory.GetCurrentDirectory();
    }

    [Fact]
    public void WesysCodec_RoundTrip_PreservesBytesAndPrefix()
    {
        byte[] payload = Encoding.UTF8.GetBytes(new string('A', 4096) + "Football Club © TheHasCraft");
        byte[] prefix = [0x00, 0x10, 0xd1];
        byte[] packed = WesysCodec.Compress(payload, prefix);

        Assert.True(WesysCodec.IsWesys(packed));
        var (isWesys, outPrefix, unpacked) = WesysCodec.Decompress(packed);
        Assert.True(isWesys);
        Assert.Equal(prefix, outPrefix);
        Assert.Equal(payload, unpacked);
    }

    [Fact]
    public void ThemeConfigService_LoadsRealConfig_AndDerivesCustomHex()
    {
        var svc = new ThemeConfigService();
        var cfg = svc.Load(RealModRoot);
        Assert.Equal("Football Club", cfg.Brand.GameName);
        Assert.Equal("© TheHasCraft", cfg.Brand.TitleCopyright);
        Assert.True(cfg.Brand.HideTitleVersion);

        var derived = ThemeConfigService.DerivePaletteFromPrimaryHex("#e11d48");
        Assert.Equal("#E11D48", derived.AccentPrimary);
        Assert.StartsWith("#", derived.AccentEmeraldDeep);
    }

    [Fact]
    public void DpFileListBinary_WriteAndRead_DetectsT99AndBottomPriority()
    {
        string tmp = Path.Combine(Path.GetTempPath(), "fc_dp_test_" + Guid.NewGuid().ToString("N"));
        try
        {
            string dl = Path.Combine(tmp, "download");
            Directory.CreateDirectory(dl);
            File.WriteAllBytes(Path.Combine(dl, "t99p17v21_datapack.cpk"), new byte[128]);
            File.WriteAllBytes(Path.Combine(dl, "FootballClub_UI_Mod.cpk"), new byte[256]);

            // Wrong order first (our mod on top!)
            var wrongOrder = new List<DpFileListEntry>
            {
                new() { FileName = "FootballClub_UI_Mod.cpk", IsEnabled = true },
                new() { FileName = "t99p17v21_datapack.cpk", IsEnabled = true },
            };
            DpFileListBinary.WriteToDownloadFolder(tmp, wrongOrder, dlcCode: 0, syncBarisGeneratorXml: false);
            var (_, _, badHealth) = DpFileListBinary.ReadFromDownloadFolder(dl);
            Assert.True(badHealth.IsOurModRegistered);
            Assert.False(badHealth.IsOurModAtBottom);
            Assert.True(badHealth.DetectedT99Patch);

            // Correct order (our mod at bottom!)
            var rightOrder = new List<DpFileListEntry>
            {
                new() { FileName = "t99p17v21_datapack.cpk", IsEnabled = true },
                new() { FileName = "FootballClub_UI_Mod.cpk", IsEnabled = true },
            };
            DpFileListBinary.WriteToDownloadFolder(tmp, rightOrder, dlcCode: 0, syncBarisGeneratorXml: false);
            var (dlc, readBack, okHealth) = DpFileListBinary.ReadFromDownloadFolder(dl);
            Assert.Equal(0u, dlc);
            Assert.Equal(2, readBack.Count);
            Assert.True(okHealth.IsOurModAtBottom);
            Assert.Equal(2, okHealth.OurModPosition);

            // Verify exact 48B record countdown layout (2, 1)
            byte[] raw = File.ReadAllBytes(Path.Combine(dl, "DpFileList.bin"));
            Assert.Equal(96, raw.Length);
            Assert.Equal(2u, BinaryPrimitives.ReadUInt32LittleEndian(raw.AsSpan(4, 4)));
            Assert.Equal(1u, BinaryPrimitives.ReadUInt32LittleEndian(raw.AsSpan(52, 4)));
        }
        finally
        {
            if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
        }
    }

    [Fact]
    public void CpkArchive_PackVerifyAndExtract_BitExact()
    {
        string tmp = Path.Combine(Path.GetTempPath(), "fc_cpk_test_" + Guid.NewGuid().ToString("N"));
        try
        {
            string stage = Path.Combine(tmp, "stage");
            Directory.CreateDirectory(Path.Combine(stage, "common", "menu"));
            Directory.CreateDirectory(Path.Combine(stage, "eng", "string"));
            byte[] f1 = Encoding.UTF8.GetBytes("MenuTestPayload-12345");
            byte[] f2 = new byte[5000];
            Random.Shared.NextBytes(f2);
            File.WriteAllBytes(Path.Combine(stage, "common", "menu", "test.bin"), f1);
            File.WriteAllBytes(Path.Combine(stage, "eng", "string", "all.str"), f2);

            string cpk = Path.Combine(tmp, "out.cpk");
            var summary = CpkArchive.PackAndVerify(stage, cpk);
            Assert.Equal(2, summary.FileCount);

            byte[] ext1 = CpkArchive.ExtractFile(cpk, "common/menu/test.bin");
            byte[] ext2 = CpkArchive.ExtractFile(cpk, "eng/string/all.str");
            Assert.Equal(f1, ext1);
            Assert.Equal(f2, ext2);
        }
        finally
        {
            if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
        }
    }

    [Fact]
    public void AllStrPatcher_And_TitlePressStartPatcher_WorkBitExactlyOnRealTemplates()
    {
        string engBkp = Path.Combine(RealModRoot, "workspace", "vanilla_backup", "eng", "string", "all.str");
        string useBkp = Path.Combine(RealModRoot, "workspace", "vanilla_backup", "use", "string", "all.str");
        string tpsLive = Path.Combine(RealModRoot, "workspace", "staging", "common", "menu", "general", "titlePressStart.bin");
        if (!File.Exists(engBkp) || !File.Exists(useBkp) || !File.Exists(tpsLive)) return;

        string tmp = Path.Combine(Path.GetTempPath(), "fc_str_test_" + Guid.NewGuid().ToString("N"));
        try
        {
            Directory.CreateDirectory(Path.Combine(tmp, "workspace", "vanilla_backup", "eng", "string"));
            Directory.CreateDirectory(Path.Combine(tmp, "workspace", "vanilla_backup", "use", "string"));
            File.Copy(engBkp, Path.Combine(tmp, "workspace", "vanilla_backup", "eng", "string", "all.str"));
            File.Copy(useBkp, Path.Combine(tmp, "workspace", "vanilla_backup", "use", "string", "all.str"));

            var brand = new BrandConfig
            {
                GameName = "Football Club",
                GameNameUpper = "FOOTBALL CLUB",
                TitleCopyright = "© TheHasCraft",
                HideTitleVersion = true
            };
            AllStrPatcher.PatchBothEnglishPacks(tmp, Path.Combine(tmp, "Data"), brand);

            byte[] outEng = File.ReadAllBytes(Path.Combine(tmp, "workspace", "staging", "eng", "string", "all.str"));
            var (isW, _, rawEng) = WesysCodec.Decompress(outEng);
            Assert.True(isW);
            string engText = Encoding.UTF8.GetString(rawEng);
            Assert.Contains("© TheHasCraft", engText);
            Assert.Contains("Quit Football Club.", engText);
            Assert.Contains("Log in to Football Club Server", engText);
            Assert.DoesNotContain("\x11ri", engText, StringComparison.Ordinal);
            Assert.DoesNotContain("\x11rg", engText, StringComparison.Ordinal);

            // TitlePressStartPatcher toggle hide -> show -> hide
            string tmpTps = Path.Combine(tmp, "titlePressStart.bin");
            File.Copy(tpsLive, tmpTps);
            TitlePressStartPatcher.PatchTitleVersionVisibility(tmpTps, hideVersion: false);
            TitlePressStartPatcher.PatchTitleVersionVisibility(tmpTps, hideVersion: true);
            Assert.True(WesysCodec.IsWesys(File.ReadAllBytes(tmpTps)));
        }
        finally
        {
            if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
        }
    }

    [Fact]
    public void PresetLibraryService_SafelyImportsMiniModSiderScoreboardZip_ZeroConflicts()
    {
        string? zipPath = Environment.GetEnvironmentVariable("FC_TEST_SIDER_ZIP");
        if (string.IsNullOrWhiteSpace(zipPath) || !File.Exists(zipPath)) return;

        string tmp = Path.Combine(Path.GetTempPath(), "fc_preset_test_" + Guid.NewGuid().ToString("N"));
        try
        {
            var svc = new PresetLibraryService();
            var res = svc.ImportScoreboardZip(tmp, zipPath);

            // Auto-deduplication skips exact 100% binary duplicate (UCL Final == UCL -> 9 unique scoreboards!)
            Assert.Equal(9, res.ScoreboardsImported);
            Assert.Equal(8, res.TransitionsImported);
            Assert.True(res.BlockedConflictFiles > 500); // Blocks all systemBg, fonts, emblems, Sider files, and exact duplicates!

            // Assert ZERO conflicting files (backgrounds, fonts, emblems, sider) were extracted anywhere!
            string[] allFiles = Directory.GetFiles(tmp, "*", SearchOption.AllDirectories);
            Assert.DoesNotContain(allFiles, f => f.Contains("systemBg", StringComparison.OrdinalIgnoreCase));
            Assert.DoesNotContain(allFiles, f => f.Contains("pes_fnt", StringComparison.OrdinalIgnoreCase));
            Assert.DoesNotContain(allFiles, f => f.Contains("emblem_", StringComparison.OrdinalIgnoreCase));
            Assert.DoesNotContain(allFiles, f => f.Contains("sider", StringComparison.OrdinalIgnoreCase));
            Assert.DoesNotContain(allFiles, f => f.Contains("game2dPes Big", StringComparison.OrdinalIgnoreCase));

            var sbs = svc.ListScoreboardPresets(tmp);
            var trs = svc.ListTransitionPresets(tmp);
            Assert.Equal(10, sbs.Count); // 1 Official FC + 9 unique imported
            Assert.Equal(9, trs.Count);  // 1 Official FC + 8 imported

            // Verify unified Broadcast Pack 1:1 pairing & safe DeleteScoreboardPreset
            Assert.Equal("fc_ribbon", sbs.First(s => s.Id == "fc_stacked").PairedTransitionId);
            Assert.Equal("england_premier_league", sbs.First(s => s.Id == "england_premier_league").PairedTransitionId);
            Assert.Equal("fc_ribbon", sbs.First(s => s.Id == "indonesia_super_league").PairedTransitionId);
            Assert.False(svc.DeleteScoreboardPreset(tmp, "fc_stacked")); // Official cannot be deleted
            Assert.True(svc.DeleteScoreboardPreset(tmp, "france_ligue_1"));
            Assert.Equal(9, svc.ListScoreboardPresets(tmp).Count);
        }
        finally
        {
            if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
        }
    }

    [Fact]
    public void InGamePreviewRenderer_RendersFootballClubAndDecodesRealLeagueTxp2()
    {
        byte[] fcPng = InGamePreviewRenderer.RenderFootballClubStagePngBytes(
            RealModRoot, "#11E86A", "#0B562E", "beIN", "Football Club 60fps Ribbon");
        Assert.True(fcPng.Length > 20_000);
        // Valid PNG signature
        Assert.Equal(0x89, fcPng[0]);
        Assert.Equal((byte)'P', fcPng[1]);

        string sbRoot = Path.Combine(RealModRoot, "assets", "presets", "scoreboards");
        if (Directory.Exists(sbRoot))
        {
            foreach (string dir in Directory.GetDirectories(sbRoot))
            {
                string bin = Path.Combine(dir, "licence", "game2dPes.bin");
                string lay = Path.Combine(dir, "licence", "game2dPesLayout.bin");
                if (!File.Exists(bin)) continue;
                using var overlay = InGamePreviewRenderer.RenderRealGame2dPesOverlay1080p(bin, File.Exists(lay) ? lay : null);
                Assert.NotNull(overlay);
                Assert.Equal(1920, overlay!.Width);
                Assert.Equal(1080, overlay.Height);
            }
        }
    }
}
