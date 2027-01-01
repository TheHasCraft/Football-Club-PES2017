using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Media.Imaging;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FootballClubStudio.App.Localization;
using FootballClubStudio.Core.Binary;
using FootballClubStudio.Core.Models;
using Microsoft.Win32;

namespace FootballClubStudio.App.ViewModels;

public sealed partial class MainViewModel
{
    // Video & Audio State (Sub-Tabs: 0 = Main Intro Video, 1 = Opening Splash Video)
    [ObservableProperty] private int _videoSubTabIndex;
    public bool IsIntroVideoSubTab  => VideoSubTabIndex == 0;
    public bool IsSplashVideoSubTab => VideoSubTabIndex == 1;

    [ObservableProperty] private string _introMp4Path = string.Empty;
    [ObservableProperty] private string _introUsmStatus = "—";
    [ObservableProperty] private double _introStartSec = 0;
    [ObservableProperty] private double _introDurationSec = 0;
    [ObservableProperty] private string _introBitrate = "8500k";
    [ObservableProperty] private bool _introNoAudio;

    [ObservableProperty] private string _splashMp4Path = string.Empty;
    [ObservableProperty] private string _splashUsmStatus = "—";
    [ObservableProperty] private bool _enableCustomMenuSfx = true;
    [ObservableProperty] private string _sfxProfile = "pes2006"; // "pes2006" | "ps5" | "vanilla"
    [ObservableProperty] private string _customSfxStatusText = string.Empty;
    [ObservableProperty] private bool _hasCustomSfxFiles;

    public string SfxPes2006Tag  => SfxProfile.Equals("pes2006", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string SfxPs5Tag      => SfxProfile.Equals("ps5", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string SfxVanillaTag  => SfxProfile.Equals("vanilla", StringComparison.OrdinalIgnoreCase) ? "Active" : "";

    partial void OnSfxProfileChanged(string value)
    {
        OnPropertyChanged(nameof(SfxPes2006Tag));
        OnPropertyChanged(nameof(SfxPs5Tag));
        OnPropertyChanged(nameof(SfxVanillaTag));
        bool enabled = !value.Equals("vanilla", StringComparison.OrdinalIgnoreCase);
        if (EnableCustomMenuSfx != enabled)
            EnableCustomMenuSfx = enabled;
    }

    [ObservableProperty] private BitmapSource? _activeVideoPosterPreview;
    [ObservableProperty] private string _activeVideoSourcePath = string.Empty;
    [ObservableProperty] private string _activeVideoFileMeta = string.Empty;
    [ObservableProperty] private string _activeVideoUsmSize = "—";

    public event Action? ReleaseVideoPlayerRequested;

    partial void OnVideoSubTabIndexChanged(int value)
    {
        OnPropertyChanged(nameof(IsIntroVideoSubTab));
        OnPropertyChanged(nameof(IsSplashVideoSubTab));
        RefreshActiveVideoStage();
    }

    partial void OnIntroMp4PathChanged(string value)
    {
        if (IsIntroVideoSubTab) RefreshActiveVideoStage();
    }

    partial void OnSplashMp4PathChanged(string value)
    {
        if (IsSplashVideoSubTab) RefreshActiveVideoStage();
    }

    [RelayCommand]
    private void SelectVideoSubTab(string idx)
    {
        if (int.TryParse(idx, out int i)) VideoSubTabIndex = i;
    }

    private void RefreshActiveVideoStage()
    {
        string path = IsIntroVideoSubTab ? IntroMp4Path : SplashMp4Path;
        ActiveVideoSourcePath = path;
        ActiveVideoUsmSize = IsIntroVideoSubTab ? IntroUsmStatus : SplashUsmStatus;

        if (!string.IsNullOrWhiteSpace(path) && File.Exists(path))
        {
            var fi = new FileInfo(path);
            ActiveVideoFileMeta = $"{fi.Name} · {fi.Length / 1024.0 / 1024.0:0.0} MB";
            try
            {
                var env = _probeSvc.Probe(ModRootPath, GameInstallPath);
                string poster = FootballClubStudio.Core.Services.InGamePreviewRenderer.EnsureVideoPosterFrame(path, env.FfmpegPath);
                ActiveVideoPosterPreview = !string.IsNullOrEmpty(poster) ? NoLockImageLoader.Load(poster, 1280) : null;
            }
            catch
            {
                ActiveVideoPosterPreview = null;
            }
        }
        else
        {
            ActiveVideoFileMeta = Loc.Instance.IsEnglish ? "No source file selected" : "Belum ada file video";
            ActiveVideoPosterPreview = null;
        }
    }

    // Deploy & Load Order State
    [ObservableProperty] private bool _deployToGame = true;
    [ObservableProperty] private bool _generatePreviewSheet;
    [ObservableProperty] private bool _includeVideoRebuild;
    [ObservableProperty] private bool _isBuilding;
    [ObservableProperty] private bool _isConsoleExpanded;
    [ObservableProperty] private int _buildProgressPercent;
    [ObservableProperty] private string _buildStageText = "Ready";
    [ObservableProperty] private string _buildLogText = string.Empty;
    [ObservableProperty] private DpEntryItemVm? _selectedDpEntry;
    [ObservableProperty] private string _dpGuardMessage = string.Empty;
    [ObservableProperty] private bool _dpGuardIsHealthy = true;
    [ObservableProperty] private int _selectedDlcIndex; // 0=No DLC, 1=DLC 1.00, 2=DLC 2.00, 3=DLC 3.00
    [ObservableProperty] private bool _moveUploadedCpk;
    [ObservableProperty] private bool _isUploadingCpk;
    [ObservableProperty] private int _cpkUploadPercent;
    [ObservableProperty] private string _cpkUploadStatus = string.Empty;

    public string[] DlcVersionOptions { get; } = ["No DLC", "DLC v1.00", "DLC v2.00", "DLC v3.00"];

    private uint _dpDlcCode;

    partial void OnSelectedDlcIndexChanged(int value)
    {
        _dpDlcCode = (uint)Math.Clamp(value, 0, 3);
        _settings.DpFileListDlcCode = _dpDlcCode;
        _settingsSvc.Save(_settings);
    }

    partial void OnEnableCustomMenuSfxChanged(bool value)
    {
        _settings.SkipMenuSfx = !value;
        _settingsSvc.Save(_settings);
        MarkDirty(DirtyAssetFlags.MenuSfx);
    }

    partial void OnDeployToGameChanged(bool value)
    {
        _settings.AutoDeployToGame = value;
        _settingsSvc.Save(_settings);
    }

    partial void OnGeneratePreviewSheetChanged(bool value)
    {
        _settings.GeneratePreviewSheet = value;
        _settingsSvc.Save(_settings);
    }

    private void RefreshVideoInfo()
    {
        var vids = _assetSvc.LoadVideos(ModRootPath);
        var pv = vids.FirstOrDefault(v => v.Target == "pv");
        if (pv is not null)
        {
            IntroMp4Path = pv.SourceMp4Path;
            IntroUsmStatus = pv.CompiledUsmExists ? $"{pv.CompiledUsmBytes / 1024.0 / 1024.0:0.0} MB" : "—";
        }

        var ci = vids.FirstOrDefault(v => v.Target == "wepes_ci");
        if (ci is not null)
        {
            SplashMp4Path = ci.SourceMp4Path;
            SplashUsmStatus = ci.CompiledUsmExists ? $"{ci.CompiledUsmBytes / 1024.0 / 1024.0:0.0} MB" : "—";
        }
        RefreshActiveVideoStage();
    }

    [RelayCommand]
    private void ChooseIntroMp4()
    {
        var dlg = new OpenFileDialog { Filter = "Video Files (*.mp4;*.mkv;*.mov)|*.mp4;*.mkv;*.mov" };
        if (dlg.ShowDialog() == true)
        {
            try
            {
                ReleaseVideoPlayerRequested?.Invoke();
                _assetSvc.CopyVideoSourceToDesign(ModRootPath, "pv", dlg.FileName);
                IntroMp4Path = Path.Combine(ModRootPath, "assets", "intro_video.mp4");
                RefreshActiveVideoStage();
                ShowBanner(Loc.Instance.IsEnglish
                    ? $"Loaded intro video: {Path.GetFileName(dlg.FileName)}."
                    : $"Video intro dimuat: {Path.GetFileName(dlg.FileName)}.");
            }
            catch (Exception ex)
            {
                ShowBanner(ex.Message, true);
            }
        }
    }

    [RelayCommand]
    private void ChooseSplashMp4()
    {
        var dlg = new OpenFileDialog { Filter = "Video Files (*.mp4;*.mkv;*.mov)|*.mp4;*.mkv;*.mov" };
        if (dlg.ShowDialog() == true)
        {
            try
            {
                ReleaseVideoPlayerRequested?.Invoke();
                _assetSvc.CopyVideoSourceToDesign(ModRootPath, "wepes_ci", dlg.FileName);
                SplashMp4Path = Path.Combine(ModRootPath, "assets", "esrb_rating_e_intro.mp4");
                RefreshActiveVideoStage();
                ShowBanner(Loc.Instance.IsEnglish
                    ? $"Loaded splash video: {Path.GetFileName(dlg.FileName)}."
                    : $"Video splash dimuat: {Path.GetFileName(dlg.FileName)}.");
            }
            catch (Exception ex)
            {
                ShowBanner(ex.Message, true);
            }
        }
    }

    [RelayCommand]
    private async Task CompileIntroVideoAsync()
    {
        if (!File.Exists(IntroMp4Path))
        {
            ShowBanner(Loc.Instance.IsEnglish ? "Intro video file not found." : "File video intro tidak ditemukan.", true);
            return;
        }
        await RunVideoCompileInternalAsync(IntroMp4Path, "pv", IntroStartSec, IntroDurationSec, IntroBitrate, IntroNoAudio);
    }

    [RelayCommand]
    private async Task CompileSplashVideoAsync()
    {
        if (!File.Exists(SplashMp4Path))
        {
            ShowBanner(Loc.Instance.IsEnglish ? "Splash video file not found." : "File video splash tidak ditemukan.", true);
            return;
        }
        await RunVideoCompileInternalAsync(SplashMp4Path, "wepes_ci", 0, 0, "8500k", false);
    }

    private async Task RunVideoCompileInternalAsync(string mp4, string target, double start, double dur, string bitrate, bool noAudio)
    {
        if (IsBuilding) return;
        ReleaseVideoPlayerRequested?.Invoke();
        ActiveTabIndex = 4;
        IsConsoleExpanded = true;
        IsBuilding = true;
        BuildProgressPercent = 5;
        ClearLog();
        _buildCts = new CancellationTokenSource();

        var prog = new Progress<BuildProgressUpdate>(u =>
        {
            BuildProgressPercent = u.Percent;
            BuildStageText = u.StageLabel;
            AppendLog(u.LogLine);
        });

        try
        {
            var res = await _buildSvc.CompileSingleVideoAsync(
                ModRootPath, GameInstallPath, mp4, target, start, dur, bitrate, noAudio, DeployToGame, prog, _buildCts.Token);
            ShowBanner(res.Summary, !res.Success);
            RefreshVideoInfo();
            RefreshEnvironment();
        }
        finally
        {
            IsBuilding = false;
            _buildCts?.Dispose();
            _buildCts = null;
        }
    }

    [RelayCommand]
    private void RefreshDpFileList()
    {
        string dlDir = Path.Combine(GameInstallPath, "download");
        var (dlc, list, _) = DpFileListBinary.ReadFromDownloadFolder(dlDir);
        _dpDlcCode = dlc;
        SelectedDlcIndex = (int)Math.Clamp(dlc, 0u, 3u);
        DpEntries.Clear();
        for (int i = 0; i < list.Count; i++)
            DpEntries.Add(new DpEntryItemVm(list[i], i + 1, UpdateDpGuardText));
        UpdateDpGuardText();
    }

    [RelayCommand]
    private async Task UploadCpkFilesAsync()
    {
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnUploadCpk"],
            Filter = "PES 2017 Archive (*.cpk)|*.cpk",
            Multiselect = true
        };
        if (dlg.ShowDialog() == true && dlg.FileNames.Length > 0)
            await ImportExternalCpkFilesAsync(dlg.FileNames);
    }

    public async Task ImportExternalCpkFilesAsync(string[] filePaths)
    {
        if (IsUploadingCpk || IsBuilding) return;
        string[] cpks = filePaths.Where(f => f.EndsWith(".cpk", StringComparison.OrdinalIgnoreCase) && File.Exists(f)).ToArray();
        if (cpks.Length == 0) return;

        bool en = Loc.Instance.IsEnglish;
        string dlDir = Path.Combine(GameInstallPath, "download");
        if (!Directory.Exists(GameInstallPath))
        {
            ShowBanner(en ? "PES 2017 folder not found. Select it in Overview first." : "Folder PES 2017 tidak ditemukan. Atur di tab Ringkasan.", true);
            return;
        }

        IsUploadingCpk = true;
        CpkUploadPercent = 0;
        var addedNames = new List<string>();
        try
        {
            for (int i = 0; i < cpks.Length; i++)
            {
                string src = cpks[i];
                string fn = Path.GetFileName(src);
                CpkUploadStatus = en
                    ? $"({i + 1}/{cpks.Length}) {(MoveUploadedCpk ? "Moving" : "Copying")} {fn}..."
                    : $"({i + 1}/{cpks.Length}) {(MoveUploadedCpk ? "Memindahkan" : "Menyalin")} {fn}...";
                var prog = new Progress<int>(p => CpkUploadPercent = p);
                string finalName = await DpFileListBinary.ImportCpkAsync(src, dlDir, MoveUploadedCpk, prog);
                addedNames.Add(finalName);
            }

            // Reload entries, enable all newly uploaded CPKs, and place them safely ABOVE FootballClub_UI_Mod.cpk!
            RefreshDpFileList();
            foreach (string name in addedNames)
            {
                var item = DpEntries.FirstOrDefault(e => e.FileName.Equals(name, StringComparison.OrdinalIgnoreCase));
                if (item is not null) item.IsEnabled = true;
            }
            var ours = DpEntries.FirstOrDefault(e => e.IsOurMod);
            if (ours is not null)
            {
                int idx = DpEntries.IndexOf(ours);
                if (idx != DpEntries.Count - 1)
                    DpEntries.Move(idx, DpEntries.Count - 1);
            }
            RenumberDpEntries();
            DpFileListBinary.WriteToDownloadFolder(GameInstallPath, DpEntries.Select(e => e.Model).ToList(), _dpDlcCode, syncBarisGeneratorXml: true);
            RefreshEnvironment();
            UpdateDpGuardText();

            ShowBanner(en
                ? $"Installed {addedNames.Count} CPK package(s) and updated DpFileList.bin (FootballClub_UI_Mod.cpk kept at bottom)."
                : $"Berhasil memasang {addedNames.Count} paket CPK & memperbarui DpFileList.bin (FootballClub_UI_Mod.cpk tetap di paling bawah).");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
        finally
        {
            IsUploadingCpk = false;
            CpkUploadPercent = 0;
            CpkUploadStatus = string.Empty;
        }
    }

    [RelayCommand]
    private void CheckAllDp()
    {
        foreach (var e in DpEntries) e.IsEnabled = true;
        UpdateDpGuardText();
    }

    [RelayCommand]
    private void UncheckAllDp()
    {
        foreach (var e in DpEntries) e.IsEnabled = e.IsOurMod;
        UpdateDpGuardText();
    }

    [RelayCommand]
    private void DeleteDpEntry(DpEntryItemVm? entry)
    {
        if (entry is null || entry.IsOurMod) return;
        bool en = Loc.Instance.IsEnglish;
        var res = MessageBox.Show(
            en ? $"Permanently delete '{entry.FileName}' ({entry.SizeFormatted}) from PES 2017\\download\\?"
               : $"Hapus permanen '{entry.FileName}' ({entry.SizeFormatted}) dari folder PES 2017\\download\\?",
            en ? "Delete CPK File" : "Hapus File CPK",
            MessageBoxButton.YesNo,
            MessageBoxImage.Warning);
        if (res != MessageBoxResult.Yes) return;

        try
        {
            string dlDir = Path.Combine(GameInstallPath, "download");
            DpFileListBinary.DeleteCpkFromDownload(dlDir, entry.FileName);
            DpEntries.Remove(entry);
            RenumberDpEntries();
            DpFileListBinary.WriteToDownloadFolder(GameInstallPath, DpEntries.Select(e => e.Model).ToList(), _dpDlcCode, syncBarisGeneratorXml: true);
            RefreshEnvironment();
            ShowBanner(en ? $"Deleted {entry.FileName}." : $"Berhasil menghapus {entry.FileName}.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    private void RenumberDpEntries()
    {
        for (int i = 0; i < DpEntries.Count; i++)
            DpEntries[i].OrderNumber = i + 1;
        UpdateDpGuardText();
    }

    private void UpdateDpGuardText()
    {
        var models = DpEntries.Select(e => e.Model).ToList();
        var health = DpFileListBinary.ComputeHealth(models, true, _dpDlcCode);
        if (!health.IsOurModRegistered)
        {
            DpGuardIsHealthy = false;
            DpGuardMessage = Loc.Instance["DpGuardWarnMissing"];
        }
        else if (!health.IsOurModAtBottom)
        {
            DpGuardIsHealthy = false;
            DpGuardMessage = Loc.Instance["DpGuardWarnOrder"];
        }
        else
        {
            DpGuardIsHealthy = true;
            DpGuardMessage = Loc.Instance["DpGuardOk"];
        }
    }

    [RelayCommand]
    private void MoveDpUp(DpEntryItemVm? entry)
    {
        entry ??= SelectedDpEntry;
        if (entry is null) return;
        int idx = DpEntries.IndexOf(entry);
        if (idx <= 0) return;
        DpEntries.Move(idx, idx - 1);
        SelectedDpEntry = entry;
        RenumberDpEntries();
    }

    [RelayCommand]
    private void MoveDpDown(DpEntryItemVm? entry)
    {
        entry ??= SelectedDpEntry;
        if (entry is null) return;
        int idx = DpEntries.IndexOf(entry);
        if (idx < 0 || idx >= DpEntries.Count - 1) return;
        DpEntries.Move(idx, idx + 1);
        SelectedDpEntry = entry;
        RenumberDpEntries();
    }

    [RelayCommand]
    private void AutoFixDpOrder()
    {
        var ours = DpEntries.FirstOrDefault(e => e.IsOurMod);
        if (ours is null)
        {
            ShowBanner(Loc.Instance.IsEnglish
                ? "Mod package not found in game download folder yet. Run Build Mod first."
                : "Paket mod belum ada di folder download game. Jalankan Build Mod terlebih dahulu.", true);
            return;
        }
        ours.IsEnabled = true;
        int idx = DpEntries.IndexOf(ours);
        if (idx != DpEntries.Count - 1)
            DpEntries.Move(idx, DpEntries.Count - 1);
        RenumberDpEntries();
        SaveDpFileList();
    }

    [RelayCommand]
    private void SaveDpFileList()
    {
        try
        {
            var models = DpEntries.Select(e => e.Model).ToList();
            DpFileListBinary.WriteToDownloadFolder(GameInstallPath, models, _dpDlcCode, syncBarisGeneratorXml: true);
            RefreshEnvironment();
            UpdateDpGuardText();
            ShowBanner(Loc.Instance.IsEnglish ? "Load order saved." : "Urutan load order disimpan.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void ToggleConsole() => IsConsoleExpanded = !IsConsoleExpanded;

    [RelayCommand]
    private async Task ApplyTitleOptionBuildAsync()
    {
        PushUiToThemeModel();
        _themeSvc.Save(ModRootPath, _theme);
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyAssetFlags.StringsAndTitle);
    }

    [RelayCommand]
    private async Task RunSmartBuildAsync()
    {
        PushUiToThemeModel();
        _themeSvc.Save(ModRootPath, _theme);
        _assetSvc.SaveTileFocusOverrides(ModRootPath, _settings);
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyFlags);
    }

    [RelayCommand]
    private async Task RunTilesQuickBuildAsync()
    {
        _assetSvc.SaveTileFocusOverrides(ModRootPath, _settings);
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyAssetFlags.MenuTiles);
    }

    [RelayCommand]
    private async Task RunMatchdayQuickBuildAsync()
    {
        PushUiToThemeModel();
        _themeSvc.Save(ModRootPath, _theme);
        DirtyAssetFlags flags = DirtyAssetFlags.BroadcastScoreboard | DirtyAssetFlags.TransitionWipe;
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: flags);
    }

    [RelayCommand]
    private async Task RunPlayerCardQuickBuildAsync()
    {
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyAssetFlags.PlayerCard);
    }

    [RelayCommand]
    private async Task RunBallsQuickBuildAsync()
    {
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyAssetFlags.MatchBalls);
    }

    [RelayCommand]
    private void SelectSfxProfile(string profile)
    {
        if (string.IsNullOrWhiteSpace(profile)) return;
        string p = profile.Trim().ToLowerInvariant();
        if (p is not ("pes2006" or "ps5" or "vanilla")) p = "pes2006";
        SfxProfile = p;
        _theme.Brand.SfxProfile = p;
        _themeSvc.Save(ModRootPath, _theme);
        _settings.SkipMenuSfx = (p == "vanilla");
        _settingsSvc.Save(_settings);
        MarkDirty(DirtyAssetFlags.MenuSfx);
        string label = p == "pes2006" ? "PES 2006 Classic" : p == "ps5" ? "Football Club / PS5" : "PES 2017 Original";
        ShowBanner(Loc.Instance.IsEnglish ? $"Menu SFX profile set to {label}." : $"Profil SFX menu diatur ke {label}.");
    }

    private void RefreshCustomSfxStatus()
    {
        string dir = Path.Combine(ModRootPath, "assets", "custom_sfx");
        int count = 0;
        if (Directory.Exists(dir))
        {
            count = Directory.GetFiles(dir)
                .Count(f => Path.GetExtension(f).ToLowerInvariant() is ".wav" or ".mp3" or ".ogg" or ".flac");
        }
        HasCustomSfxFiles = count > 0;
        CustomSfxStatusText = count > 0
            ? (Loc.Instance.IsEnglish ? $"{count} custom audio file(s) active in custom_sfx/" : $"{count} file audio kustom aktif di custom_sfx/")
            : (Loc.Instance.IsEnglish ? "No custom WAV/MP3 files (using built-in DSP)" : "Belum ada file WAV/MP3 kustom (pakai DSP bawaan)");
    }

    [RelayCommand]
    private void ImportCustomSfxFiles()
    {
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnImportCustomSfx"],
            Filter = "Audio Files (*.wav;*.mp3;*.ogg;*.flac)|*.wav;*.mp3;*.ogg;*.flac",
            Multiselect = true
        };
        if (dlg.ShowDialog() != true || dlg.FileNames.Length == 0) return;

        try
        {
            string dir = Path.Combine(ModRootPath, "assets", "custom_sfx");
            Directory.CreateDirectory(dir);
            foreach (string f in dlg.FileNames)
                File.Copy(f, Path.Combine(dir, Path.GetFileName(f)), overwrite: true);
            RefreshCustomSfxStatus();
            if (SfxProfile.Equals("vanilla", StringComparison.OrdinalIgnoreCase))
                SelectSfxProfile("pes2006");
            else
                MarkDirty(DirtyAssetFlags.MenuSfx);
            ShowBanner(Loc.Instance.IsEnglish
                ? $"Imported {dlg.FileNames.Length} custom SFX file(s) -> assets\\custom_sfx\\."
                : $"Berhasil mengimpor {dlg.FileNames.Length} file SFX kustom -> assets\\custom_sfx\\.");
        }
        catch (Exception ex) { ShowBanner(ex.Message, true); }
    }

    [RelayCommand]
    private void OpenCustomSfxFolder()
    {
        string dir = Path.Combine(ModRootPath, "assets", "custom_sfx");
        Directory.CreateDirectory(dir);
        System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo("explorer.exe", $"\"{dir}\"") { UseShellExecute = true });
    }

    [RelayCommand]
    private void ClearCustomSfxFiles()
    {
        string dir = Path.Combine(ModRootPath, "assets", "custom_sfx");
        if (Directory.Exists(dir))
        {
            foreach (string f in Directory.GetFiles(dir))
                try { File.Delete(f); } catch { }
        }
        RefreshCustomSfxStatus();
        MarkDirty(DirtyAssetFlags.MenuSfx);
        ShowBanner(Loc.Instance.IsEnglish ? "Cleared custom SFX files." : "File SFX kustom dibersihkan.");
    }

    [RelayCommand]
    private async Task RunSfxQuickBuildAsync()
    {
        PushUiToThemeModel();
        _themeSvc.Save(ModRootPath, _theme);
        await ExecuteBuildInternalAsync(forceFull: false, explicitFlags: DirtyAssetFlags.MenuSfx);
    }

    [RelayCommand]
    private async Task RunFullBuildAsync()
    {
        PushUiToThemeModel();
        _themeSvc.Save(ModRootPath, _theme);
        _assetSvc.SaveTileFocusOverrides(ModRootPath, _settings);
        await ExecuteBuildInternalAsync(forceFull: true, explicitFlags: DirtyAssetFlags.FullRebuild);
    }

    private async Task ExecuteBuildInternalAsync(bool forceFull, DirtyAssetFlags explicitFlags)
    {
        if (IsBuilding) return;
        ActiveTabIndex = 4;
        IsConsoleExpanded = true;
        IsBuilding = true;
        BuildProgressPercent = 3;
        BuildStageText = "Starting...";
        ClearLog();
        _buildCts = new CancellationTokenSource();

        var req = new BuildRequest
        {
            DirtyFlags = explicitFlags,
            ForceFullRebuild = forceFull,
            ThemePreset = SelectedPreset,
            TvBug = TvBugMode,
            ScoreboardPresetId = ActiveScoreboardPresetId,
            TransitionPresetId = ActiveTransitionPresetId,
            SfxProfile = SfxProfile,
            SkipMenuSfx = SfxProfile.Equals("vanilla", StringComparison.OrdinalIgnoreCase),
            RebuildVideos = forceFull && IncludeVideoRebuild,
            GeneratePreview = forceFull && GeneratePreviewSheet,
            DeployToGame = DeployToGame,
            CoreArtworkBinFilters = _dirtyCoreBinFilters.ToList()
        };

        var prog = new Progress<BuildProgressUpdate>(u =>
        {
            BuildProgressPercent = u.Percent;
            BuildStageText = u.StageLabel;
            AppendLog(u.LogLine);
        });

        try
        {
            var res = await _buildSvc.RunBuildAsync(ModRootPath, GameInstallPath, _theme, req, prog, _buildCts.Token);
            if (res.Success)
            {
                ClearDirty();
                RefreshEnvironment();
                RefreshDpFileList();
                RefreshAssets();
            }
            ShowBanner(res.Summary, !res.Success);
        }
        finally
        {
            IsBuilding = false;
            _buildCts?.Dispose();
            _buildCts = null;
        }
    }

    private readonly StringBuilder _logBuffer = new();

    [RelayCommand]
    private void CancelBuild() => _buildCts?.Cancel();

    [RelayCommand]
    private void ClearLog()
    {
        _logBuffer.Clear();
        BuildLogText = string.Empty;
    }

    [RelayCommand]
    private void CopyLog()
    {
        if (string.IsNullOrEmpty(BuildLogText)) return;
        try
        {
            Clipboard.SetText(BuildLogText);
            ShowBanner(Loc.Instance.IsEnglish ? "Build log copied to clipboard." : "Log build disalin ke clipboard.");
        }
        catch { }
    }

    private void AppendLog(string line)
    {
        if (string.IsNullOrEmpty(line)) return;
        if (_logBuffer.Length > 0) _logBuffer.AppendLine();
        _logBuffer.Append(line);
        BuildLogText = _logBuffer.ToString();
    }
}
