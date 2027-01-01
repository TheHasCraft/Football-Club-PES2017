using System.IO;
using System.Windows.Media.Imaging;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using FootballClubStudio.App.Localization;
using FootballClubStudio.Core.Models;
using Microsoft.Win32;

namespace FootballClubStudio.App.ViewModels;

public sealed partial class MainViewModel
{
    // Appearance Sub-Tabs: 0 = Theme & Title Screen, 1 = Core Artwork, 2 = 41 Menu Tiles
    [ObservableProperty] private int _appearanceSubTabIndex;
    public bool IsThemeSubTab   => AppearanceSubTabIndex == 0;
    public bool IsCoreArtSubTab => AppearanceSubTabIndex == 1;
    public bool IsTilesSubTab   => AppearanceSubTabIndex == 2;

    partial void OnAppearanceSubTabIndexChanged(int value)
    {
        OnPropertyChanged(nameof(IsThemeSubTab));
        OnPropertyChanged(nameof(IsCoreArtSubTab));
        OnPropertyChanged(nameof(IsTilesSubTab));
    }

    // Matchday Sub-Tabs: 0 = Broadcast Packs, 1 = Player Card, 2 = Match Balls (3D + 2D Thumbnails)
    [ObservableProperty] private int _matchdaySubTabIndex;
    public bool IsBroadcastPacksSubTab => MatchdaySubTabIndex == 0;
    public bool IsPlayerCardSubTab     => MatchdaySubTabIndex == 1;
    public bool IsMatchBallsSubTab     => MatchdaySubTabIndex == 2;

    [ObservableProperty] private MatchBallSlotVm? _selectedMatchBall;

    // Broadcast Stage Preview Mode: 0 = Match HUD (Scoreboard + Live TV), 1 = Replay Wipe (.usm)
    [ObservableProperty] private int _stagePreviewMode;
    public bool IsStageHudMode  => StagePreviewMode == 0;
    public bool IsStageWipeMode => StagePreviewMode == 1;

    [ObservableProperty] private bool _isAdvancedWipeExpanded;
    [ObservableProperty] private bool _isTransitionOverridden;
    [ObservableProperty] private string _activePackAccentHex = "#11E86A";
    [ObservableProperty] private string _activePackTvBugLabel = "10 Live TV Styles + PNG";
    [ObservableProperty] private string _activePackDefaultTransitionId = "fc_ribbon";

    partial void OnMatchdaySubTabIndexChanged(int value)
    {
        OnPropertyChanged(nameof(IsBroadcastPacksSubTab));
        OnPropertyChanged(nameof(IsPlayerCardSubTab));
        OnPropertyChanged(nameof(IsMatchBallsSubTab));
        RefreshMatchdayStagePreview();
    }

    partial void OnStagePreviewModeChanged(int value)
    {
        OnPropertyChanged(nameof(IsStageHudMode));
        OnPropertyChanged(nameof(IsStageWipeMode));
        RefreshMatchdayStagePreview();
    }

    // Tile Search & Real-Time Focal Point
    [ObservableProperty] private string _tileSearchQuery = string.Empty;
    [ObservableProperty] private MenuTileItemVm? _selectedTile;

    // Live Focal-Point Pan Transform (gives real visual feedback when dragging sliders!)
    public double TilePreviewOffsetX => -((SelectedTile?.FocusX ?? 0.65) - 0.5) * 44.0;
    public double TilePreviewOffsetY => -((SelectedTile?.FocusY ?? 0.35) - 0.5) * 28.0;
    public double TileFocusMarkerLeft => Math.Clamp((SelectedTile?.FocusX ?? 0.65) * 260.0, 12, 248);
    public double TileFocusMarkerTop  => Math.Clamp((SelectedTile?.FocusY ?? 0.35) * 140.0, 12, 128);

    // Matchday Presets & Live TV State
    [ObservableProperty] private string _activeScoreboardPresetId = "fc_stacked";
    [ObservableProperty] private string _activeScoreboardName = "Football Club Stacked";
    [ObservableProperty] private string _activeTransitionPresetId = "fc_ribbon";
    [ObservableProperty] private string _activeTransitionName = "Football Club 60fps Ribbon";
    [ObservableProperty] private BitmapSource? _matchdayStagePreview;
    [ObservableProperty] private BitmapSource? _overviewScoreboardPreview;
    [ObservableProperty] private BitmapSource? _overviewWipePreview;
    [ObservableProperty] private BitmapSource? _customTvBugPreview;
    [ObservableProperty] private bool _hasCustomTvBugImage;

    // Player Card Preview State
    [ObservableProperty] private string _sampleCardOvr = "91";
    [ObservableProperty] private string _sampleCardPos = "ST";
    [ObservableProperty] private string _sampleCardName = "MBAPPÉ";
    [ObservableProperty] private BitmapSource? _playerCardMasterPreview;

    public bool IsFcOfficialScoreboard => ActiveScoreboardPresetId.Equals("fc_stacked", StringComparison.OrdinalIgnoreCase);
    public bool IsExternalScoreboard => !IsFcOfficialScoreboard;

    public bool TvBugVisibleInPreview => IsFcOfficialScoreboard && !TvBugMode.Equals("None", StringComparison.OrdinalIgnoreCase);
    public bool IsTvBugCustomPreview => TvBugVisibleInPreview && TvBugMode.Equals("Custom", StringComparison.OrdinalIgnoreCase) && HasCustomTvBugImage;
    public bool IsTvBugTextPreview => TvBugVisibleInPreview && !IsTvBugCustomPreview;
    public string TvBugDisplayText => TvBugMode.Equals("FC", StringComparison.OrdinalIgnoreCase) ? "FC" : TvBugMode.Equals("Custom", StringComparison.OrdinalIgnoreCase) ? "CUSTOM" : "PESN";

    public string TvPesnTag   => TvBugMode.Equals("PESN", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string TvFcTag     => TvBugMode.Equals("FC", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string TvCustomTag => TvBugMode.Equals("Custom", StringComparison.OrdinalIgnoreCase) ? "Active" : "";
    public string TvNoneTag   => TvBugMode.Equals("None", StringComparison.OrdinalIgnoreCase) ? "Active" : "";

    private void NotifyTvBugStates()
    {
        OnPropertyChanged(nameof(IsFcOfficialScoreboard));
        OnPropertyChanged(nameof(IsExternalScoreboard));
        OnPropertyChanged(nameof(TvBugVisibleInPreview));
        OnPropertyChanged(nameof(IsTvBugCustomPreview));
        OnPropertyChanged(nameof(IsTvBugTextPreview));
        OnPropertyChanged(nameof(TvBugDisplayText));
        OnPropertyChanged(nameof(TvPesnTag));
        OnPropertyChanged(nameof(TvFcTag));
        OnPropertyChanged(nameof(TvCustomTag));
        OnPropertyChanged(nameof(TvNoneTag));
    }

    partial void OnTileSearchQueryChanged(string value) => ApplyTileFilter();

    partial void OnSelectedTileChanged(MenuTileItemVm? oldValue, MenuTileItemVm? newValue)
    {
        if (oldValue is not null) oldValue.IsSelected = false;
        if (newValue is not null) newValue.IsSelected = true;
        OnPropertyChanged(nameof(SelectedTileFocusXPercent));
        OnPropertyChanged(nameof(SelectedTileFocusYPercent));
        OnPropertyChanged(nameof(TilePreviewOffsetX));
        OnPropertyChanged(nameof(TilePreviewOffsetY));
        OnPropertyChanged(nameof(TileFocusMarkerLeft));
        OnPropertyChanged(nameof(TileFocusMarkerTop));
    }

    public double SelectedTileFocusXPercent
    {
        get => (SelectedTile?.FocusX ?? 0.65) * 100.0;
        set
        {
            if (SelectedTile is null) return;
            SelectedTile.FocusX = Math.Clamp(value / 100.0, 0.1, 0.9);
            PersistTileFocus(SelectedTile);
            OnPropertyChanged();
            OnPropertyChanged(nameof(TilePreviewOffsetX));
            OnPropertyChanged(nameof(TileFocusMarkerLeft));
        }
    }

    public double SelectedTileFocusYPercent
    {
        get => (SelectedTile?.FocusY ?? 0.35) * 100.0;
        set
        {
            if (SelectedTile is null) return;
            SelectedTile.FocusY = Math.Clamp(value / 100.0, 0.1, 0.9);
            PersistTileFocus(SelectedTile);
            OnPropertyChanged();
            OnPropertyChanged(nameof(TilePreviewOffsetY));
            OnPropertyChanged(nameof(TileFocusMarkerTop));
        }
    }

    private void PersistTileFocus(MenuTileItemVm tile)
    {
        _settings.TileFocusOverrides[tile.TileName] = new TileFocusOverride { FocusX = tile.FocusX, FocusY = tile.FocusY };
        _settingsSvc.Save(_settings);
        _assetSvc.SaveTileFocusOverrides(ModRootPath, _settings);
        MarkDirty(DirtyAssetFlags.MenuTiles);
    }

    private void RefreshAssets()
    {
        bool en = Loc.Instance.IsEnglish;
        CoreArtworks.Clear();
        foreach (var art in _assetSvc.LoadCoreArtworks(ModRootPath))
            CoreArtworks.Add(new CoreArtworkItemVm(art, en));

        AllMenuTiles.Clear();
        foreach (var t in _assetSvc.LoadMenuTiles(ModRootPath, _settings))
            AllMenuTiles.Add(new MenuTileItemVm(t));

        ApplyTileFilter();
        SelectedTile = FilteredMenuTiles.FirstOrDefault();

        string titlePng = Path.Combine(ModRootPath, "assets", "start_screen_football_club_v2.png");
        TitleScreenBgPreview = NoLockImageLoader.Load(titlePng, 1280);
        RefreshMainMenuPreviewAssets();

        string cardPng = Path.Combine(ModRootPath, "assets", "player_card_master.png");
        PlayerCardMasterPreview = NoLockImageLoader.Load(cardPng, 420);

        string customTvPng = Path.Combine(ModRootPath, "assets", "custom_tv_bug.png");
        HasCustomTvBugImage = File.Exists(customTvPng);
        CustomTvBugPreview = HasCustomTvBugImage ? NoLockImageLoader.Load(customTvPng, 320) : null;
        NotifyTvBugStates();

        RefreshVideoInfo();
        RefreshMatchBalls();
    }

    private void RefreshMatchBalls()
    {
        string prevId = SelectedMatchBall?.Id ?? "ball018";
        MatchBallSlots.Clear();
        bool en = Loc.Instance.IsEnglish;
        var defs = new (string Id, string Name, string Detail)[]
        {
            ("ball018", en ? "Default Official Match Ball" : "Bola Resmi Utama (Default)", "ball018 · Exhibition & Compe"),
            ("ball016", en ? "Modern Pro Match Ball"       : "Bola Pro Modern",             "ball016 · Generic Modern"),
            ("ball000", en ? "Classic 32-Panel Ball"       : "Bola Klasik 32-Panel",        "ball000 · Classic Match")
        };

        string customDir = _assetSvc.GetCustomBallsDir(ModRootPath);
        string cacheDir = Path.Combine(ModRootPath, "workspace", "output", "ball_previews");
        string modelRoot = Path.Combine(ModRootPath, "workspace", "vanilla_backup", "matchday_overhaul", "common", "render", "model", "ball");

        foreach (var (id, name, detail) in defs)
        {
            bool sel = id.Equals(prevId, StringComparison.OrdinalIgnoreCase);
            var vm = new MatchBallSlotVm(id, name, detail, sel);
            RefreshSingleBallVm(vm, customDir, cacheDir, modelRoot);
            MatchBallSlots.Add(vm);
        }
        SelectedMatchBall = MatchBallSlots.FirstOrDefault(b => b.IsSelected) ?? MatchBallSlots.FirstOrDefault();
    }

    private static void RefreshSingleBallVm(MatchBallSlotVm vm, string customDir, string cacheDir, string modelRoot)
    {
        string customTex = Path.Combine(customDir, $"{vm.Id}_custom.png");
        string customThumb = Path.Combine(customDir, $"{vm.Id}_thumb.png");
        string cachedTex = Path.Combine(cacheDir, $"{vm.Id}_tex.png");
        string cachedThumb = Path.Combine(cacheDir, $"{vm.Id}_thumb.png");
        string ballModel = Path.Combine(modelRoot, vm.Id, "ball.model");

        vm.HasCustomTexture = File.Exists(customTex);
        vm.HasCustomThumb = File.Exists(customThumb);

        string activeTex = vm.HasCustomTexture ? customTex : cachedTex;
        vm.FlatTexturePreview = File.Exists(activeTex) ? NoLockImageLoader.Load(activeTex, 320) : null;

        if (vm.HasCustomThumb)
        {
            vm.SpherePreview = NoLockImageLoader.Load(customThumb, 256);
        }
        else if (vm.HasCustomTexture)
        {
            byte[]? liveSphere = FootballClubStudio.Core.Services.InGamePreviewRenderer.RenderBallSpherePreviewBytes(customTex, ballModel, vm.Id);
            vm.SpherePreview = liveSphere is not null ? NoLockImageLoader.LoadFromBytes(liveSphere) : vm.FlatTexturePreview;
        }
        else
        {
            vm.SpherePreview = File.Exists(cachedThumb) ? NoLockImageLoader.Load(cachedThumb, 256) : null;
        }
    }

    [RelayCommand]
    private void SelectMatchBall(MatchBallSlotVm? ball)
    {
        if (ball is null) return;
        foreach (var b in MatchBallSlots) b.IsSelected = (b.Id == ball.Id);
        SelectedMatchBall = ball;
    }

    [RelayCommand]
    private void UploadCustomBallTexture()
    {
        if (SelectedMatchBall is null) return;
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnUploadBallTex"],
            Filter = "Image Files (*.png;*.jpg;*.jpeg;*.bmp;*.webp)|*.png;*.jpg;*.jpeg;*.bmp;*.webp"
        };
        if (dlg.ShowDialog() != true) return;
        try
        {
            _assetSvc.SaveCustomBallTexture(ModRootPath, SelectedMatchBall.Id, dlg.FileName);
            RefreshSingleBallVm(SelectedMatchBall, _assetSvc.GetCustomBallsDir(ModRootPath), Path.Combine(ModRootPath, "workspace", "output", "ball_previews"), Path.Combine(ModRootPath, "workspace", "vanilla_backup", "matchday_overhaul", "common", "render", "model", "ball"));
            MarkDirty(DirtyAssetFlags.MatchBalls);
            ShowBanner(Loc.Instance.IsEnglish
                ? $"Loaded custom 3D texture for {SelectedMatchBall.DisplayName} (2D menu sphere preview updated automatically)."
                : $"Tekstur 3D kustom dimuat untuk {SelectedMatchBall.DisplayName} (foto menu 2D otomatis diperbarui).");
        }
        catch (Exception ex) { ShowBanner(ex.Message, true); }
    }

    [RelayCommand]
    private void UploadCustomBallThumb()
    {
        if (SelectedMatchBall is null) return;
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnUploadBallThumb"],
            Filter = "Image Files (*.png;*.jpg;*.jpeg;*.bmp;*.webp)|*.png;*.jpg;*.jpeg;*.bmp;*.webp"
        };
        if (dlg.ShowDialog() != true) return;
        try
        {
            _assetSvc.SaveCustomBallThumb(ModRootPath, SelectedMatchBall.Id, dlg.FileName);
            RefreshSingleBallVm(SelectedMatchBall, _assetSvc.GetCustomBallsDir(ModRootPath), Path.Combine(ModRootPath, "workspace", "output", "ball_previews"), Path.Combine(ModRootPath, "workspace", "vanilla_backup", "matchday_overhaul", "common", "render", "model", "ball"));
            MarkDirty(DirtyAssetFlags.MatchBalls);
            ShowBanner(Loc.Instance.IsEnglish
                ? $"Loaded custom 2D menu photo for {SelectedMatchBall.DisplayName}."
                : $"Foto menu 2D kustom dimuat untuk {SelectedMatchBall.DisplayName}.");
        }
        catch (Exception ex) { ShowBanner(ex.Message, true); }
    }

    [RelayCommand]
    private void ResetSelectedBall()
    {
        if (SelectedMatchBall is null) return;
        _assetSvc.ResetCustomBall(ModRootPath, SelectedMatchBall.Id);
        RefreshSingleBallVm(SelectedMatchBall, _assetSvc.GetCustomBallsDir(ModRootPath), Path.Combine(ModRootPath, "workspace", "output", "ball_previews"), Path.Combine(ModRootPath, "workspace", "vanilla_backup", "matchday_overhaul", "common", "render", "model", "ball"));
        MarkDirty(DirtyAssetFlags.MatchBalls);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Restored default Football Club ball for {SelectedMatchBall.DisplayName}."
            : $"Bola dikembalikan ke bawaan Football Club untuk {SelectedMatchBall.DisplayName}.");
    }

    private void RefreshPresets()
    {
        ScoreboardPresets.Clear();
        foreach (var sb in _presetSvc.ListScoreboardPresets(ModRootPath, AccentPrimaryHex))
        {
            bool sel = sb.Id.Equals(ActiveScoreboardPresetId, StringComparison.OrdinalIgnoreCase);
            ScoreboardPresets.Add(new ScoreboardPresetVm(sb, sel));
        }
        var curSb = ScoreboardPresets.FirstOrDefault(s => s.IsSelected) ?? ScoreboardPresets.FirstOrDefault();
        if (curSb is not null)
        {
            ActiveScoreboardPresetId = curSb.Id;
            ActiveScoreboardName = curSb.Name;
            ActivePackAccentHex = curSb.AccentHex;
            ActivePackTvBugLabel = curSb.BuiltInTvBugLabel;
            ActivePackDefaultTransitionId = curSb.PairedTransitionId;
            curSb.IsSelected = true;
        }

        TransitionPresets.Clear();
        foreach (var tr in _presetSvc.ListTransitionPresets(ModRootPath))
        {
            bool sel = tr.Id.Equals(ActiveTransitionPresetId, StringComparison.OrdinalIgnoreCase);
            TransitionPresets.Add(new TransitionPresetVm(tr, sel));
        }
        var curTr = TransitionPresets.FirstOrDefault(t => t.IsSelected) ?? TransitionPresets.FirstOrDefault();
        if (curTr is not null)
        {
            ActiveTransitionPresetId = curTr.Id;
            ActiveTransitionName = curTr.Name;
            curTr.IsSelected = true;
        }

        IsTransitionOverridden = !ActiveTransitionPresetId.Equals(ActivePackDefaultTransitionId, StringComparison.OrdinalIgnoreCase);

        NotifyTvBugStates();
        RefreshTvBugPresetList();
        RefreshMatchdayStagePreview();
    }

    private void RefreshTvBugPresetList()
    {
        TvBugPresets.Clear();
        foreach (var opt in FootballClubStudio.Core.Services.InGamePreviewRenderer.AllTvBugOptions)
        {
            bool sel = opt.Id.Equals(TvBugMode, StringComparison.OrdinalIgnoreCase);
            TvBugPresets.Add(new TvBugPresetVm(opt.Id, opt.Title, opt.Subtitle, opt.BadgeColorHex, sel));
        }
    }

    public void RefreshMatchdayStagePreview()
    {
        try
        {
            BitmapSource? sbImg = null;
            if (IsFcOfficialScoreboard)
            {
                ActivePackAccentHex = AccentPrimaryHex;
                byte[] png = FootballClubStudio.Core.Services.InGamePreviewRenderer.RenderFootballClubStagePngBytes(
                    ModRootPath, AccentPrimaryHex, AccentDeepHex, TvBugMode, ActiveTransitionName);
                sbImg = NoLockImageLoader.LoadFromBytes(png);
            }
            else
            {
                var curSb = ScoreboardPresets.FirstOrDefault(s => s.Id.Equals(ActiveScoreboardPresetId, StringComparison.OrdinalIgnoreCase));
                if (curSb is not null && !string.IsNullOrEmpty(curSb.Model.FolderPath))
                {
                    string sbPng = FootballClubStudio.Core.Services.InGamePreviewRenderer.EnsureExternalScoreboardPreview(
                        ModRootPath, curSb.Model.FolderPath, curSb.Name, curSb.AccentHex, ActiveTransitionName);
                    if (!string.IsNullOrEmpty(sbPng) && File.Exists(sbPng))
                        sbImg = NoLockImageLoader.Load(sbPng, 1280);
                }
            }

            BitmapSource? wipeImg = null;
            var curTr = TransitionPresets.FirstOrDefault(t => t.Id.Equals(ActiveTransitionPresetId, StringComparison.OrdinalIgnoreCase));
            if (curTr is not null && File.Exists(curTr.Model.PrimaryUsmPath))
            {
                var env = _probeSvc.Probe(ModRootPath, GameInstallPath);
                string wipePng = FootballClubStudio.Core.Services.InGamePreviewRenderer.EnsureTransitionWipePreview(
                    curTr.Model.FolderPath, curTr.Model.PrimaryUsmPath, env.FfmpegPath);
                if (!string.IsNullOrEmpty(wipePng) && File.Exists(wipePng))
                    wipeImg = NoLockImageLoader.Load(wipePng, 1280);
            }

            OverviewScoreboardPreview = sbImg;
            OverviewWipePreview = wipeImg;
            MatchdayStagePreview = IsStageWipeMode ? (wipeImg ?? sbImg) : sbImg;
        }
        catch { }
    }

    private void ApplyTileFilter()
    {
        FilteredMenuTiles.Clear();
        string q = TileSearchQuery.Trim();
        foreach (var t in AllMenuTiles)
        {
            if (string.IsNullOrEmpty(q)
                || t.DisplayName.Contains(q, StringComparison.OrdinalIgnoreCase)
                || t.TileName.Contains(q, StringComparison.OrdinalIgnoreCase)
                || t.CategoryAlias.Contains(q, StringComparison.OrdinalIgnoreCase))
            {
                FilteredMenuTiles.Add(t);
            }
        }
    }

    [RelayCommand]
    private void SelectAppearanceSubTab(string idx)
    {
        if (int.TryParse(idx, out int i)) AppearanceSubTabIndex = i;
    }

    [RelayCommand]
    private void SelectMatchdaySubTab(string idx)
    {
        if (int.TryParse(idx, out int i)) MatchdaySubTabIndex = i;
    }

    [RelayCommand]
    private void SelectStagePreviewMode(string idx)
    {
        if (int.TryParse(idx, out int i)) StagePreviewMode = i;
    }

    [RelayCommand]
    private void ToggleAdvancedWipe()
    {
        IsAdvancedWipeExpanded = !IsAdvancedWipeExpanded;
    }

    public void ApplyPreviewBroadcastPackInMemory(ScoreboardPresetVm preset)
    {
        foreach (var sb in ScoreboardPresets) sb.IsSelected = (sb.Id == preset.Id);
        ActiveScoreboardPresetId = preset.Id;
        ActiveScoreboardName = preset.Name;
        ActivePackAccentHex = preset.AccentHex;
        ActivePackTvBugLabel = preset.BuiltInTvBugLabel;
        ActivePackDefaultTransitionId = preset.PairedTransitionId;

        var matchedTr = TransitionPresets.FirstOrDefault(t => t.Id.Equals(preset.PairedTransitionId, StringComparison.OrdinalIgnoreCase))
            ?? TransitionPresets.FirstOrDefault();
        if (matchedTr is not null)
        {
            foreach (var tr in TransitionPresets) tr.IsSelected = (tr.Id == matchedTr.Id);
            ActiveTransitionPresetId = matchedTr.Id;
            ActiveTransitionName = matchedTr.Name;
        }
        IsTransitionOverridden = false;
        NotifyTvBugStates();
        RefreshMatchdayStagePreview();
    }

    [RelayCommand]
    private void SelectScoreboardPreset(ScoreboardPresetVm? preset)
    {
        if (preset is null) return;
        foreach (var sb in ScoreboardPresets) sb.IsSelected = (sb.Id == preset.Id);
        ActiveScoreboardPresetId = preset.Id;
        ActiveScoreboardName = preset.Name;
        ActivePackAccentHex = preset.AccentHex;
        ActivePackTvBugLabel = preset.BuiltInTvBugLabel;
        ActivePackDefaultTransitionId = preset.PairedTransitionId;

        // 1-Click Broadcast Pack: automatically pair the matching Replay Wipe transition!
        var matchedTr = TransitionPresets.FirstOrDefault(t => t.Id.Equals(preset.PairedTransitionId, StringComparison.OrdinalIgnoreCase))
            ?? TransitionPresets.FirstOrDefault();
        if (matchedTr is not null)
        {
            foreach (var tr in TransitionPresets) tr.IsSelected = (tr.Id == matchedTr.Id);
            ActiveTransitionPresetId = matchedTr.Id;
            ActiveTransitionName = matchedTr.Name;
            _theme.Brand.TransitionPreset = matchedTr.Id;
        }
        IsTransitionOverridden = false;

        _theme.Brand.ScoreboardPreset = preset.Id;
        _themeSvc.Save(ModRootPath, _theme);
        NotifyTvBugStates();
        RefreshMatchdayStagePreview();
        MarkDirty(DirtyAssetFlags.BroadcastScoreboard | DirtyAssetFlags.TransitionWipe);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Broadcast Pack selected: {preset.Name} (with {ActiveTransitionName})."
            : $"Paket Siaran dipilih: {preset.Name} (beserta {ActiveTransitionName}).");
    }

    [RelayCommand]
    private void SelectTransitionPreset(TransitionPresetVm? preset)
    {
        if (preset is null) return;
        foreach (var tr in TransitionPresets) tr.IsSelected = (tr.Id == preset.Id);
        ActiveTransitionPresetId = preset.Id;
        ActiveTransitionName = preset.Name;
        IsTransitionOverridden = !preset.Id.Equals(ActivePackDefaultTransitionId, StringComparison.OrdinalIgnoreCase);
        _theme.Brand.TransitionPreset = preset.Id;
        _themeSvc.Save(ModRootPath, _theme);
        RefreshMatchdayStagePreview();
        MarkDirty(DirtyAssetFlags.TransitionWipe);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Transition override applied: {preset.Name}."
            : $"Override transisi diterapkan: {preset.Name}.");
    }

    [RelayCommand]
    private void ResetTransitionToPackDefault()
    {
        var defTr = TransitionPresets.FirstOrDefault(t => t.Id.Equals(ActivePackDefaultTransitionId, StringComparison.OrdinalIgnoreCase));
        if (defTr is not null) SelectTransitionPreset(defTr);
    }

    [RelayCommand]
    private async Task ImportCustomWipeAsync()
    {
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnImportWipe"],
            Filter = "Replay Wipe (*.usm;*.mp4;*.mkv;*.mov)|*.usm;*.mp4;*.mkv;*.mov"
        };
        if (dlg.ShowDialog() != true) return;

        bool en = Loc.Instance.IsEnglish;
        string ext = Path.GetExtension(dlg.FileName).ToLowerInvariant();
        try
        {
            string newId;
            if (ext == ".usm")
            {
                newId = _presetSvc.ImportCustomTransitionUsm(ModRootPath, dlg.FileName);
            }
            else
            {
                ShowBanner(en ? "Converting video to 60fps PES 2017 Replay Wipe..." : "Mengonversi video ke Transisi Replay 60fps PES 2017...");
                var (id, destUsm, _) = _presetSvc.PrepareCustomTransitionTarget(ModRootPath, dlg.FileName);
                await Task.Run(() =>
                {
                    var psi = new System.Diagnostics.ProcessStartInfo
                    {
                        FileName = "node",
                        Arguments = $".\\pipeline\\build_wipe_usm.js --from-video \"{dlg.FileName}\" --out \"{destUsm}\"",
                        WorkingDirectory = ModRootPath,
                        RedirectStandardError = true,
                        RedirectStandardOutput = true,
                        UseShellExecute = false,
                        CreateNoWindow = true
                    };
                    using var p = System.Diagnostics.Process.Start(psi)
                        ?? throw new InvalidOperationException("Failed to launch node.");
                    string err = p.StandardError.ReadToEnd();
                    string outStr = p.StandardOutput.ReadToEnd();
                    p.WaitForExit();
                    if (p.ExitCode != 0)
                        throw new InvalidOperationException(string.IsNullOrWhiteSpace(err) ? outStr : err.Trim());
                });
                newId = id;
            }

            RefreshPresets();
            var created = TransitionPresets.FirstOrDefault(t => t.Id.Equals(newId, StringComparison.OrdinalIgnoreCase));
            if (created is not null)
            {
                SelectTransitionPreset(created);
                StagePreviewMode = 1;
            }
            ShowBanner(en
                ? $"Imported custom Replay Wipe: {created?.Name ?? newId}."
                : $"Transisi Replay kustom berhasil diimpor: {created?.Name ?? newId}.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    private void RefreshMainMenuPreviewAssets()
    {
        string submenuBgPng = Path.Combine(ModRootPath, "assets", "bg_common_submenu_v2.png");
        MenuSubmenuBgPreview = File.Exists(submenuBgPng) ? NoLockImageLoader.Load(submenuBgPng, 1280) : null;
        MenuTileVersusPreview = ResolveLiveTilePreview("dmmTile_exhibition");
        MenuTileMyClubPreview = ResolveLiveTilePreview("dmmTile_myClub");
        MenuTileTrainingPreview = ResolveLiveTilePreview("dmmTile_training");
    }

    private BitmapSource? ResolveLiveTilePreview(string tileBaseName)
    {
        string customDir = Path.Combine(ModRootPath, "assets", "tiles_custom");
        if (Directory.Exists(customDir))
        {
            foreach (string ext in new[] { ".png", ".jpg", ".jpeg", ".webp", ".bmp" })
            {
                string customPath = Path.Combine(customDir, tileBaseName + ext);
                if (File.Exists(customPath))
                    return NoLockImageLoader.Load(customPath, 420);
            }
        }
        string defPath = Path.Combine(ModRootPath, "assets", "tiles_all_42", tileBaseName + ".png");
        return File.Exists(defPath) ? NoLockImageLoader.Load(defPath, 420) : null;
    }

    [RelayCommand]
    private void JumpToTitleScreen()
    {
        ActiveTabIndex = 1;
        AppearanceSubTabIndex = 0;
        ThemePreviewMode = 1;
    }

    [RelayCommand]
    private void JumpToScoreboard()
    {
        ActiveTabIndex = 2;
        MatchdaySubTabIndex = 0;
        StagePreviewMode = 0;
    }

    [RelayCommand]
    private void JumpToReplayWipe()
    {
        ActiveTabIndex = 2;
        MatchdaySubTabIndex = 0;
        StagePreviewMode = 1;
    }

    [RelayCommand]
    private void JumpToPlayerCard()
    {
        ActiveTabIndex = 2;
        MatchdaySubTabIndex = 1;
    }

    [RelayCommand]
    private void DeleteScoreboardPreset(ScoreboardPresetVm? preset)
    {
        if (preset is null || preset.IsBuiltIn) return;
        bool en = Loc.Instance.IsEnglish;
        var confirm = System.Windows.MessageBox.Show(
            en ? $"Delete imported Broadcast Pack '{preset.Name}' from Studio library?"
               : $"Hapus Paket Siaran impor '{preset.Name}' dari perpustakaan Studio?",
            en ? "Delete Broadcast Pack" : "Hapus Paket Siaran",
            System.Windows.MessageBoxButton.YesNo,
            System.Windows.MessageBoxImage.Question);
        if (confirm != System.Windows.MessageBoxResult.Yes) return;

        try
        {
            bool wasActive = ActiveScoreboardPresetId.Equals(preset.Id, StringComparison.OrdinalIgnoreCase);
            _presetSvc.DeleteScoreboardPreset(ModRootPath, preset.Id);
            if (wasActive)
            {
                ActiveScoreboardPresetId = "fc_stacked";
                ActiveTransitionPresetId = "fc_ribbon";
                _theme.Brand.ScoreboardPreset = "fc_stacked";
                _theme.Brand.TransitionPreset = "fc_ribbon";
                _themeSvc.Save(ModRootPath, _theme);
                MarkDirty(DirtyAssetFlags.BroadcastScoreboard | DirtyAssetFlags.TransitionWipe);
            }
            RefreshPresets();
            ShowBanner(en
                ? $"Deleted Broadcast Pack: {preset.Name}."
                : $"Paket Siaran dihapus: {preset.Name}.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void SyncMenuAccentToActivePack()
    {
        if (string.IsNullOrWhiteSpace(ActivePackAccentHex)) return;
        CustomHexInput = ActivePackAccentHex;
        ApplyCustomHex();
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Menu accent color synced to {ActiveScoreboardName} ({ActivePackAccentHex})."
            : $"Warna aksen menu diselaraskan dengan {ActiveScoreboardName} ({ActivePackAccentHex}).");
    }

    [RelayCommand]
    private void ImportScoreboardPackZip()
    {
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnImportPack"],
            Filter = "Scoreboard Archive (*.zip)|*.zip"
        };
        if (dlg.ShowDialog() != true) return;

        try
        {
            var res = _presetSvc.ImportScoreboardZip(ModRootPath, dlg.FileName);
            RefreshPresets();
            ShowBanner(Loc.Instance.IsEnglish
                ? $"Imported {res.ScoreboardsImported} scoreboards & {res.TransitionsImported} transitions ({res.BlockedConflictFiles} conflicting files safely filtered)."
                : $"Berhasil mengimpor {res.ScoreboardsImported} scoreboard & {res.TransitionsImported} transisi ({res.BlockedConflictFiles} file bentrok disaring otomatis).");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void SetTvBug(string mode)
    {
        TvBugMode = mode;
        _theme.Brand.TvBugDefault = mode;
        _themeSvc.Save(ModRootPath, _theme);
        foreach (var tv in TvBugPresets) tv.IsSelected = tv.Id.Equals(mode, StringComparison.OrdinalIgnoreCase);
        NotifyTvBugStates();
        RefreshMatchdayStagePreview();
        MarkDirty(DirtyAssetFlags.BroadcastScoreboard);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Live TV watermark set to {mode}."
            : $"Watermark Live TV diatur ke {mode}.");
    }

    [RelayCommand]
    private void UploadCustomTvLogo()
    {
        var dlg = new OpenFileDialog
        {
            Title = Loc.Instance["BtnUploadTvLogo"],
            Filter = "Image Files (*.png;*.jpg;*.jpeg)|*.png;*.jpg;*.jpeg"
        };
        if (dlg.ShowDialog() != true) return;

        try
        {
            _assetSvc.SaveCustomTvBugLogo(ModRootPath, dlg.FileName);
            string customTvPng = Path.Combine(ModRootPath, "assets", "custom_tv_bug.png");
            HasCustomTvBugImage = File.Exists(customTvPng);
            CustomTvBugPreview = NoLockImageLoader.Load(customTvPng, 320);
            SetTvBug("Custom");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void ReplaceCoreArtwork(CoreArtworkItemVm? item)
    {
        if (item is null) return;
        var dlg = new OpenFileDialog
        {
            Title = item.Title,
            Filter = "Image Files (*.png;*.jpg;*.jpeg;*.bmp;*.webp)|*.png;*.jpg;*.jpeg;*.bmp;*.webp"
        };
        if (dlg.ShowDialog() == true)
            ApplyCoreArtworkReplacement(item, dlg.FileName);
    }

    public void ApplyCoreArtworkReplacement(CoreArtworkItemVm item, string sourceFile)
    {
        try
        {
            _assetSvc.ReplaceCoreArtwork(sourceFile, item.FullPath);
            item.RefreshImage();

            if (item.Id == "title_screen")
                TitleScreenBgPreview = NoLockImageLoader.Load(item.FullPath, 1280);
            else if (item.Id == "submenu_bg")
                MenuSubmenuBgPreview = NoLockImageLoader.Load(item.FullPath, 1280);
            else if (item.Id == "player_card")
                PlayerCardMasterPreview = NoLockImageLoader.Load(item.FullPath, 420);

            if (item.Id == "player_card")
                MarkDirty(DirtyAssetFlags.PlayerCard);
            else if (item.Id == "brand_logo")
                MarkDirty(DirtyAssetFlags.FullRebuild);
            else
            {
                if (!string.IsNullOrWhiteSpace(item.BinFilter))
                    _dirtyCoreBinFilters.Add(item.BinFilter);
                MarkDirty(DirtyAssetFlags.CoreArtwork);
            }

            ShowBanner(Loc.Instance.IsEnglish
                ? $"Updated {item.Title}."
                : $"{item.Title} diperbarui.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void ReplacePlayerCardMaster()
    {
        var cardArt = CoreArtworks.FirstOrDefault(a => a.Id == "player_card");
        if (cardArt is not null) ReplaceCoreArtwork(cardArt);
    }

    [RelayCommand]
    private void SelectTile(MenuTileItemVm? tile)
    {
        if (tile is not null) SelectedTile = tile;
    }

    [RelayCommand]
    private void SetCustomPhotoForSelectedTile()
    {
        if (SelectedTile is null) return;
        var dlg = new OpenFileDialog
        {
            Title = SelectedTile.DisplayName,
            Filter = "Image Files (*.png;*.jpg;*.jpeg;*.bmp;*.webp)|*.png;*.jpg;*.jpeg;*.bmp;*.webp"
        };
        if (dlg.ShowDialog() == true)
            ApplyCustomTilePhoto(SelectedTile, dlg.FileName);
    }

    public void ApplyCustomTilePhoto(MenuTileItemVm tile, string sourceFile)
    {
        try
        {
            _assetSvc.SetCustomTilePhoto(ModRootPath, tile.Model, sourceFile);
            tile.RefreshState();
            RefreshMainMenuPreviewAssets();
            MarkDirty(DirtyAssetFlags.MenuTiles);
            ShowBanner(Loc.Instance.IsEnglish
                ? $"Custom photo set for {tile.DisplayName}."
                : $"Foto kustom dipasang untuk {tile.DisplayName}.");
        }
        catch (Exception ex)
        {
            ShowBanner(ex.Message, true);
        }
    }

    [RelayCommand]
    private void ResetSelectedTileToDefault()
    {
        if (SelectedTile is null) return;
        _assetSvc.RemoveCustomTilePhoto(ModRootPath, SelectedTile.Model);
        SelectedTile.RefreshState();
        RefreshMainMenuPreviewAssets();
        MarkDirty(DirtyAssetFlags.MenuTiles);
        ShowBanner(Loc.Instance.IsEnglish
            ? $"Restored {SelectedTile.DisplayName} to default."
            : $"{SelectedTile.DisplayName} dikembalikan ke bawaan.");
    }
}
