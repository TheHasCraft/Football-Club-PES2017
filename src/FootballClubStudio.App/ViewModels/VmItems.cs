using System.IO;
using System.Windows.Media.Imaging;
using CommunityToolkit.Mvvm.ComponentModel;
using FootballClubStudio.Core.Models;
using FootballClubStudio.Core.Services;

namespace FootballClubStudio.App.ViewModels;

public static class NoLockImageLoader
{
    public static BitmapSource? Load(string? path, int decodeWidth = 0)
    {
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) return null;
        try
        {
            byte[] bytes = File.ReadAllBytes(path);
            using var ms = new MemoryStream(bytes);
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            if (decodeWidth > 0) bmp.DecodePixelWidth = decodeWidth;
            bmp.StreamSource = ms;
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }
        catch
        {
            return null;
        }
    }

    public static BitmapSource? LoadFromBytes(byte[]? bytes)
    {
        if (bytes is null || bytes.Length == 0) return null;
        try
        {
            using var ms = new MemoryStream(bytes);
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.StreamSource = ms;
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }
        catch
        {
            return null;
        }
    }
}

public sealed partial class ThemePresetItemVm : ObservableObject
{
    public string Id { get; }
    public string DisplayName { get; }
    public string Subtitle { get; }
    public string AccentPrimaryHex { get; }
    public bool IsBuiltIn { get; }
    public bool CanDelete => !IsBuiltIn && !Id.Equals("FC_Custom", StringComparison.OrdinalIgnoreCase);
    public string ActiveTag => IsSelected ? "Active" : "";

    [ObservableProperty] private bool _isSelected;
    partial void OnIsSelectedChanged(bool value) => OnPropertyChanged(nameof(ActiveTag));

    public ThemePresetItemVm(string id, string displayName, string subtitle, string accentPrimaryHex, bool isBuiltIn, bool isSelected)
    {
        Id = id;
        DisplayName = displayName;
        Subtitle = subtitle;
        AccentPrimaryHex = accentPrimaryHex;
        IsBuiltIn = isBuiltIn;
        _isSelected = isSelected;
    }
}

public sealed partial class TvBugPresetVm : ObservableObject
{
    public string Id { get; }
    public string Title { get; }
    public string Subtitle { get; }
    public string BadgeColorHex { get; }
    public string ActiveTag => IsSelected ? "Active" : "";

    [ObservableProperty] private bool _isSelected;
    partial void OnIsSelectedChanged(bool value) => OnPropertyChanged(nameof(ActiveTag));

    public TvBugPresetVm(string id, string title, string subtitle, string badgeHex, bool isSelected)
    {
        Id = id;
        Title = title;
        Subtitle = subtitle;
        BadgeColorHex = badgeHex;
        _isSelected = isSelected;
    }
}

public sealed partial class CoreArtworkItemVm : ObservableObject
{
    public CoreArtworkAsset Model { get; }

    public string Id => Model.Id;
    public string RelativeDesignPath => Model.RelativeDesignPath;
    public string FullPath => Model.FullPath;
    public string RecommendedSpec => Model.RecommendedSpec;
    public string BinFilter => Model.BinFilter;

    [ObservableProperty] private string _title = string.Empty;
    [ObservableProperty] private string _subtitle = string.Empty;
    [ObservableProperty] private string _dimensionsText = string.Empty;
    [ObservableProperty] private BitmapSource? _previewImage;

    public CoreArtworkItemVm(CoreArtworkAsset model, bool isEnglish)
    {
        Model = model;
        RefreshLocale(isEnglish);
        RefreshImage();
    }

    public void RefreshLocale(bool isEnglish)
    {
        Title = isEnglish ? Model.TitleEn : Model.TitleId;
        Subtitle = isEnglish ? Model.SubtitleEn : Model.SubtitleId;
    }

    public void RefreshImage()
    {
        Model.Exists = File.Exists(Model.FullPath);
        if (Model.Exists)
        {
            var (w, h) = AssetCatalogService.ReadImageDimensionsNoLock(Model.FullPath);
            Model.Width = w;
            Model.Height = h;
            DimensionsText = w > 0 ? $"{w}×{h}" : "OK";
            PreviewImage = NoLockImageLoader.Load(Model.FullPath, 480);
        }
        else
        {
            DimensionsText = "—";
            PreviewImage = null;
        }
    }
}

public sealed partial class MenuTileItemVm : ObservableObject
{
    public MenuTileAsset Model { get; }

    public string TileName => Model.TileName;
    public string DisplayName => Model.DisplayName;
    public string CategoryAlias => Model.CategoryAlias;
    public string CompiledPngPath => Model.CompiledPngPath;

    [ObservableProperty] private bool _isSelected;
    [ObservableProperty] private bool _hasCustomOverride;
    [ObservableProperty] private string _customPhotoFileName = string.Empty;
    [ObservableProperty] private double _focusX;
    [ObservableProperty] private double _focusY;
    [ObservableProperty] private BitmapSource? _thumbnail;

    public MenuTileItemVm(MenuTileAsset model)
    {
        Model = model;
        _focusX = model.FocusX;
        _focusY = model.FocusY;
        RefreshState();
    }

    public void RefreshState()
    {
        HasCustomOverride = Model.HasCustomOverride;
        CustomPhotoFileName = Model.HasCustomOverride ? Path.GetFileName(Model.CustomPhotoPath!) : string.Empty;
        string displaySrc = Model.HasCustomOverride && File.Exists(Model.CustomPhotoPath)
            ? Model.CustomPhotoPath!
            : Model.CompiledPngPath;
        Thumbnail = NoLockImageLoader.Load(displaySrc, 360);
    }
}

public sealed partial class ScoreboardPresetVm : ObservableObject
{
    public ScoreboardPresetInfo Model { get; }

    public string Id => Model.Id;
    public string Name => Model.Name;
    public string Category => Model.Category;
    public bool IsBuiltIn => Model.IsBuiltIn;
    public bool CanDelete => !Model.IsBuiltIn;
    public string AccentHex => Model.AccentHex;
    public bool SupportsLiveTvOverlay => Model.SupportsLiveTvOverlay;
    public string PairedTransitionId => Model.PairedTransitionId;
    public string PairedTransitionName => Model.PairedTransitionName;
    public string BuiltInTvBugLabel => Model.BuiltInTvBugLabel;
    public string PackSubtitle => IsBuiltIn
        ? $"{Category} · {BuiltInTvBugLabel}"
        : $"{Category} · {BuiltInTvBugLabel}";
    public string ActiveTag => IsSelected ? "Active" : "";

    [ObservableProperty] private bool _isSelected;
    partial void OnIsSelectedChanged(bool value) => OnPropertyChanged(nameof(ActiveTag));

    public ScoreboardPresetVm(ScoreboardPresetInfo model, bool isSelected)
    {
        Model = model;
        _isSelected = isSelected;
    }
}

public sealed partial class TransitionPresetVm : ObservableObject
{
    public TransitionPresetInfo Model { get; }

    public string Id => Model.Id;
    public string Name => Model.Name;
    public string Category => Model.Category;
    public bool IsBuiltIn => Model.IsBuiltIn;
    public bool CanDelete => !Model.IsBuiltIn;
    public string SizeFormatted => Model.SizeFormatted;
    public string ActiveTag => IsSelected ? "Active" : "";

    [ObservableProperty] private bool _isSelected;
    partial void OnIsSelectedChanged(bool value) => OnPropertyChanged(nameof(ActiveTag));

    public TransitionPresetVm(TransitionPresetInfo model, bool isSelected)
    {
        Model = model;
        _isSelected = isSelected;
    }
}

public sealed partial class MatchBallSlotVm : ObservableObject
{
    public string Id { get; }
    public string DisplayName { get; }
    public string SlotDetail { get; }
    public string ActiveTag => IsSelected ? "Active" : "";

    [ObservableProperty] private bool _isSelected;
    [ObservableProperty] private bool _hasCustomTexture;
    [ObservableProperty] private bool _hasCustomThumb;
    [ObservableProperty] private BitmapSource? _spherePreview;
    [ObservableProperty] private BitmapSource? _flatTexturePreview;

    public bool HasAnyOverride => HasCustomTexture || HasCustomThumb;

    partial void OnIsSelectedChanged(bool value) => OnPropertyChanged(nameof(ActiveTag));
    partial void OnHasCustomTextureChanged(bool value) => OnPropertyChanged(nameof(HasAnyOverride));
    partial void OnHasCustomThumbChanged(bool value) => OnPropertyChanged(nameof(HasAnyOverride));

    public MatchBallSlotVm(string id, string displayName, string slotDetail, bool isSelected)
    {
        Id = id;
        DisplayName = displayName;
        SlotDetail = slotDetail;
        _isSelected = isSelected;
    }
}

public sealed partial class DpEntryItemVm : ObservableObject
{
    public DpFileListEntry Model { get; }

    public string FileName => Model.FileName;
    public string SizeFormatted => Model.SizeFormatted;
    public string Tag => Model.Tag;
    public bool IsOurMod => Model.IsOurMod;
    public bool CanDelete => !Model.IsOurMod && Model.ExistsOnDisk;
    public bool IsT99Patch => Model.IsT99Patch;
    public bool ExistsOnDisk => Model.ExistsOnDisk;

    [ObservableProperty] private int _orderNumber;
    [ObservableProperty] private bool _isEnabled;

    private readonly Action _onChanged;

    public DpEntryItemVm(DpFileListEntry model, int orderNumber, Action onChanged)
    {
        Model = model;
        _orderNumber = orderNumber;
        _isEnabled = model.IsEnabled;
        _onChanged = onChanged;
    }

    partial void OnIsEnabledChanged(bool value)
    {
        Model.IsEnabled = value;
        _onChanged();
    }
}
