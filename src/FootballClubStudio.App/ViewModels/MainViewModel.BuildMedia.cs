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

    private uint _dpDlcCode;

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
        DpEntries.Clear();
        for (int i = 0; i < list.Count; i++)
            DpEntries.Add(new DpEntryItemVm(list[i], i + 1, UpdateDpGuardText));
        UpdateDpGuardText();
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
    private async Task RunSfxQuickBuildAsync()
    {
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
            SkipMenuSfx = !EnableCustomMenuSfx,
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
