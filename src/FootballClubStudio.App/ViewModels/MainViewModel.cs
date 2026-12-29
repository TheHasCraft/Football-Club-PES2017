using System.Collections.ObjectModel;
using System.Diagnostics;
using System.IO;
using System.Windows.Media.Imaging;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FootballClubStudio.App.Localization;
using FootballClubStudio.Core.Models;
using FootballClubStudio.Core.Services;
using Microsoft.Win32;

namespace FootballClubStudio.App.ViewModels;

public sealed partial class MainViewModel : ObservableObject
{
    private readonly StudioSettingsService _settingsSvc = new();
    private readonly ThemeConfigService _themeSvc = new();
    private readonly EnvironmentProbeService _probeSvc = new();
    private readonly AssetCatalogService _assetSvc = new();
    private readonly PresetLibraryService _presetSvc = new();
    private readonly BuildOrchestratorService _buildSvc = new();

    private StudioSettings _settings = new();
    private ThemeConfig _theme = new();
    private CancellationTokenSource? _buildCts;

    // 5 Focused Studio Modules: 0=Overview, 1=Appearance&Tiles, 2=Matchday&Presets, 3=Video&Audio, 4=Deploy&LoadOrder
    [ObservableProperty] private int _activeTabIndex;

    public bool IsOverviewTab   => ActiveTabIndex == 0;
    public bool IsAppearanceTab => ActiveTabIndex == 1;
    public bool IsMatchdayTab   => ActiveTabIndex == 2;
    public bool IsMediaTab      => ActiveTabIndex == 3;
    public bool IsDeployTab     => ActiveTabIndex == 4;

    partial void OnActiveTabIndexChanged(int value)
    {
        OnPropertyChanged(nameof(IsOverviewTab));
        OnPropertyChanged(nameof(IsAppearanceTab));
        OnPropertyChanged(nameof(IsMatchdayTab));
        OnPropertyChanged(nameof(IsMediaTab));
        OnPropertyChanged(nameof(IsDeployTab));
    }

    // Toast / Banner
    [ObservableProperty] private string _statusBannerText = string.Empty;
    [ObservableProperty] private bool _hasStatusBanner;
    [ObservableProperty] private bool _statusBannerIsError;
    [ObservableProperty] private DirtyAssetFlags _dirtyFlags = DirtyAssetFlags.None;
    [ObservableProperty] private bool _hasPendingChanges;

    // Workspace & Overview Status
    [ObservableProperty] private string _modRootPath = string.Empty;
    [ObservableProperty] private string _gameInstallPath = string.Empty;
    [ObservableProperty] private string _overviewPackageStatus = "—";
    [ObservableProperty] private string _overviewPackageUpdated = string.Empty;
    [ObservableProperty] private string _overviewDpStatus = "—";
    [ObservableProperty] private string _overviewDpDetail = string.Empty;
    [ObservableProperty] private bool _overviewDpIsHealthy;

    // Theme & Title Screen (Note: GameName / Copyright locked in backend; ONLY HideTitleVersion toggle exposed!)
    [ObservableProperty] private string _selectedPreset = "FC_Green";
    [ObservableProperty] private string _accentPrimaryHex = "#11E86A";
    [ObservableProperty] private string _accentDeepHex = "#0B562E";
    [ObservableProperty] private string _customHexInput = "#11E86A";
    [ObservableProperty] private bool _hideTitleVersion = true;
    [ObservableProperty] private string _tvBugMode = "PESN";
    [ObservableProperty] private BitmapSource? _titleScreenBgPreview;

    // Read-only locked brand display for live Title Screen preview
    public string LockedCopyrightDisplay => string.IsNullOrWhiteSpace(_theme.Brand.TitleCopyright) ? "© TheHasCraft" : _theme.Brand.TitleCopyright;
    public bool ShowPreviewVersion => !HideTitleVersion;

    // Active state tags for shadcn/ui Preset Row Buttons
    public string GreenPresetTag  => SelectedPreset.Equals("FC_Green", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string CyanPresetTag   => SelectedPreset.Equals("FC_Cyan", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string GoldPresetTag   => SelectedPreset.Equals("FC_Gold", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string CustomPresetTag => SelectedPreset.Equals("FC_Custom", StringComparison.OrdinalIgnoreCase) ? "Active" : "";

    // Collections
    public ObservableCollection<CoreArtworkItemVm> CoreArtworks { get; } = new();
    public ObservableCollection<MenuTileItemVm> AllMenuTiles { get; } = new();
    public ObservableCollection<MenuTileItemVm> FilteredMenuTiles { get; } = new();
    public ObservableCollection<ScoreboardPresetVm> ScoreboardPresets { get; } = new();
    public ObservableCollection<TransitionPresetVm> TransitionPresets { get; } = new();
    public ObservableCollection<TvBugPresetVm> TvBugPresets { get; } = new();
    public ObservableCollection<DpEntryItemVm> DpEntries { get; } = new();

    private readonly List<string> _dirtyCoreBinFilters = new();

    public MainViewModel()
    {
        LoadEverything();
    }

    public void LoadEverything()
    {
        _settings = _settingsSvc.Load();
        Loc.Instance.SetLanguage(_settings.Language);

        ModRootPath = _settings.ModRootPath;
        GameInstallPath = _settings.GameInstallPath;
        DeployToGame = _settings.AutoDeployToGame;
        GeneratePreviewSheet = _settings.GeneratePreviewSheet;
        EnableCustomMenuSfx = !_settings.SkipMenuSfx;

        _theme = _themeSvc.Load(ModRootPath);
        SyncFromThemeModel();
        RefreshEnvironment();
        RefreshAssets();
        RefreshPresets();
        RefreshDpFileList();
        ClearDirty();
    }

    private void SyncFromThemeModel()
    {
        SelectedPreset = _theme.Preset;
        var pal = _theme.GetActiveAccent();
        AccentPrimaryHex = pal.AccentPrimary;
        AccentDeepHex = pal.AccentEmeraldDeep;
        CustomHexInput = pal.AccentPrimary;
        HideTitleVersion = _theme.Brand.HideTitleVersion;
        TvBugMode = string.IsNullOrWhiteSpace(_theme.Brand.TvBugDefault) ? "PESN" : _theme.Brand.TvBugDefault;
        ActiveScoreboardPresetId = string.IsNullOrWhiteSpace(_theme.Brand.ScoreboardPreset) ? "fc_stacked" : _theme.Brand.ScoreboardPreset;
        ActiveTransitionPresetId = string.IsNullOrWhiteSpace(_theme.Brand.TransitionPreset) ? "fc_ribbon" : _theme.Brand.TransitionPreset;

        App.UpdateStudioAccent(AccentPrimaryHex, AccentDeepHex);
        NotifyPresetActiveTags();
        NotifyTvBugStates();
        OnPropertyChanged(nameof(LockedCopyrightDisplay));
        OnPropertyChanged(nameof(ShowPreviewVersion));
    }

    private void NotifyPresetActiveTags()
    {
        OnPropertyChanged(nameof(GreenPresetTag));
        OnPropertyChanged(nameof(CyanPresetTag));
        OnPropertyChanged(nameof(GoldPresetTag));
        OnPropertyChanged(nameof(CustomPresetTag));
    }

    partial void OnHideTitleVersionChanged(bool value)
    {
        OnPropertyChanged(nameof(ShowPreviewVersion));
        MarkDirty(DirtyAssetFlags.StringsAndTitle);
    }

    private void MarkDirty(DirtyAssetFlags flag)
    {
        DirtyFlags |= flag;
        HasPendingChanges = DirtyFlags != DirtyAssetFlags.None;
    }

    private void ClearDirty()
    {
        DirtyFlags = DirtyAssetFlags.None;
        HasPendingChanges = false;
        _dirtyCoreBinFilters.Clear();
    }

    public event Action<string, bool>? ToastShown;

    public void ShowBanner(string message, bool isError = false)
    {
        StatusBannerText = message;
        StatusBannerIsError = isError;
        HasStatusBanner = true;
        ToastShown?.Invoke(message, isError);
    }

    [RelayCommand]
    private void DismissBanner() => HasStatusBanner = false;

    [RelayCommand]
    private void Navigate(string tabIdx)
    {
        if (int.TryParse(tabIdx, out int idx))
            ActiveTabIndex = idx;
    }

    [RelayCommand]
    private void SetLanguage(string lang)
    {
        Loc.Instance.SetLanguage(lang);
        _settings.Language = Loc.Instance.CurrentLanguage;
        _settingsSvc.Save(_settings);

        bool isEn = Loc.Instance.IsEnglish;
        foreach (var art in CoreArtworks) art.RefreshLocale(isEn);
        UpdateDpGuardText();
        RefreshEnvironment();
    }

    [RelayCommand]
    private void RefreshEnvironment()
    {
        var env = _probeSvc.Probe(ModRootPath, GameInstallPath);
        bool en = Loc.Instance.IsEnglish;

        if (env.DeployedCpkExists)
        {
            OverviewPackageStatus = $"{env.LiveStagingFileCount} files · {env.DeployedCpkBytes / 1024.0 / 1024.0:0.0} MB";
            OverviewPackageUpdated = env.DeployedCpkUpdatedAt.HasValue
                ? (en ? $"Updated {env.DeployedCpkUpdatedAt:dd MMM, HH:mm}" : $"Diperbarui {env.DeployedCpkUpdatedAt:dd MMM, HH:mm}")
                : string.Empty;
        }
        else
        {
            OverviewPackageStatus = en ? "Not installed yet" : "Belum terpasang";
            OverviewPackageUpdated = en ? "Click Build Mod to create package" : "Klik Build Mod untuk membuat paket";
        }

        OverviewDpIsHealthy = env.DpHealth.IsOurModRegistered && env.DpHealth.IsOurModAtBottom;
        if (OverviewDpIsHealthy)
        {
            OverviewDpStatus = env.DpHealth.DetectedT99Patch
                ? (en ? "Healthy · T99 Ready" : "Aman · Siap dengan T99")
                : (en ? "Priority Healthy" : "Prioritas Aman");
            OverviewDpDetail = en
                ? $"Bottom slot (#{env.DpHealth.OurModPosition} of {env.DpHealth.TotalActiveCpks})"
                : $"Posisi paling bawah (#{env.DpHealth.OurModPosition} dari {env.DpHealth.TotalActiveCpks})";
        }
        else if (env.DpHealth.IsOurModRegistered)
        {
            OverviewDpStatus = en ? "Order Conflict" : "Urutan Perlu Diperbaiki";
            OverviewDpDetail = en
                ? $"Slot #{env.DpHealth.OurModPosition}/{env.DpHealth.TotalActiveCpks} — open Deploy to fix"
                : $"Posisi #{env.DpHealth.OurModPosition}/{env.DpHealth.TotalActiveCpks} — perbaiki di tab Deploy";
        }
        else
        {
            OverviewDpStatus = en ? "Not Registered" : "Belum Terdaftar";
            OverviewDpDetail = en ? "Enable package in Deploy & Load Order" : "Aktifkan paket di tab Deploy & Urutan";
        }
    }

    [RelayCommand]
    private void BrowseModRoot()
    {
        var dlg = new OpenFolderDialog { Title = Loc.Instance["OvModFolder"], InitialDirectory = ModRootPath };
        if (dlg.ShowDialog() == true)
        {
            ModRootPath = dlg.FolderName;
            _settings.ModRootPath = ModRootPath;
            _settingsSvc.Save(_settings);
            LoadEverything();
            ShowBanner(Loc.Instance.IsEnglish ? "Workspace folder updated." : "Folder workspace diperbarui.");
        }
    }

    [RelayCommand]
    private void BrowseGameDir()
    {
        var dlg = new OpenFolderDialog { Title = Loc.Instance["OvGameFolder"], InitialDirectory = GameInstallPath };
        if (dlg.ShowDialog() == true)
        {
            GameInstallPath = dlg.FolderName;
            _settings.GameInstallPath = GameInstallPath;
            _settingsSvc.Save(_settings);
            RefreshEnvironment();
            RefreshDpFileList();
            ShowBanner(Loc.Instance.IsEnglish ? "PES 2017 installation folder updated." : "Folder PES 2017 diperbarui.");
        }
    }

    [RelayCommand]
    private void OpenGameFolder()
    {
        if (Directory.Exists(GameInstallPath))
            Process.Start(new ProcessStartInfo("explorer.exe", $"\"{GameInstallPath}\"") { UseShellExecute = true });
    }

    [RelayCommand]
    private void OpenContactSheet()
    {
        string sheet = Path.Combine(ModRootPath, "workspace", "output", "preview_contact_sheet.png");
        if (File.Exists(sheet))
            Process.Start(new ProcessStartInfo(sheet) { UseShellExecute = true });
        else
            ShowBanner(Loc.Instance.IsEnglish
                ? "Contact Sheet not generated yet. Enable it in Deploy and run Full Rebuild."
                : "Contact Sheet belum dibuat. Aktifkan opsinya di tab Deploy lalu jalankan Rebuild Penuh.", true);
    }

    [RelayCommand]
    private void SelectPreset(string presetName)
    {
        ThemeConfigService.ApplyPreset(_theme, presetName);
        SelectedPreset = _theme.Preset;
        var pal = _theme.GetActiveAccent();
        AccentPrimaryHex = pal.AccentPrimary;
        AccentDeepHex = pal.AccentEmeraldDeep;
        CustomHexInput = pal.AccentPrimary;
        App.UpdateStudioAccent(AccentPrimaryHex, AccentDeepHex);
        NotifyPresetActiveTags();
        _themeSvc.Save(ModRootPath, _theme);
        RefreshMatchdayStagePreview();
        MarkDirty(DirtyAssetFlags.ThemeColors);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Color palette switched to {presetName}."
            : $"Palet warna diganti ke {presetName}.");
    }

    [RelayCommand]
    private void ApplyCustomHex()
    {
        string norm = ThemeConfigService.NormalizeHex(CustomHexInput);
        var derived = ThemeConfigService.DerivePaletteFromPrimaryHex(norm);
        _theme.Presets["FC_Custom"] = derived;
        ThemeConfigService.ApplyPreset(_theme, "FC_Custom");

        SelectedPreset = "FC_Custom";
        AccentPrimaryHex = derived.AccentPrimary;
        AccentDeepHex = derived.AccentEmeraldDeep;
        CustomHexInput = derived.AccentPrimary;
        App.UpdateStudioAccent(AccentPrimaryHex, AccentDeepHex);
        NotifyPresetActiveTags();
        _themeSvc.Save(ModRootPath, _theme);
        RefreshMatchdayStagePreview();
        MarkDirty(DirtyAssetFlags.ThemeColors);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Custom color {norm} applied."
            : $"Warna kustom {norm} diterapkan.");
    }

    private void PushUiToThemeModel()
    {
        _theme.Brand.HideTitleVersion = HideTitleVersion;
        _theme.Brand.TvBugDefault = TvBugMode;
        _theme.Brand.ScoreboardPreset = ActiveScoreboardPresetId;
        _theme.Brand.TransitionPreset = ActiveTransitionPresetId;
    }

    [RelayCommand]
    private void ExportProfile()
    {
        var dlg = new SaveFileDialog
        {
            Filter = "Theme Profile (*.json)|*.json",
            FileName = $"FootballClub_Profile_{SelectedPreset}.json"
        };
        if (dlg.ShowDialog() == true)
        {
            PushUiToThemeModel();
            _themeSvc.ExportProfile(dlg.FileName, _theme);
            ShowBanner(Loc.Instance.IsEnglish ? $"Profile exported to {Path.GetFileName(dlg.FileName)}." : $"Profil diekspor ke {Path.GetFileName(dlg.FileName)}.");
        }
    }

    [RelayCommand]
    private void ImportProfile()
    {
        var dlg = new OpenFileDialog { Filter = "Theme Profile (*.json)|*.json" };
        if (dlg.ShowDialog() == true)
        {
            try
            {
                var imported = _themeSvc.ImportProfile(dlg.FileName);
                // Preserve locked Football Club / © TheHasCraft brand identity
                imported.Brand.GameName = _theme.Brand.GameName;
                imported.Brand.GameNameUpper = _theme.Brand.GameNameUpper;
                imported.Brand.TitleCopyright = _theme.Brand.TitleCopyright;
                _theme = imported;
                _themeSvc.Save(ModRootPath, _theme);
                SyncFromThemeModel();
                RefreshPresets();
                MarkDirty(DirtyAssetFlags.ThemeColors | DirtyAssetFlags.StringsAndTitle);
                ShowBanner(Loc.Instance.IsEnglish ? "Theme profile imported." : "Profil tema berhasil diimpor.");
            }
            catch (Exception ex)
            {
                ShowBanner(ex.Message, true);
            }
        }
    }
}
