namespace FootballClubStudio.Core.Models;

public sealed class CoreArtworkAsset
{
    public string Id { get; set; } = string.Empty;
    public string TitleId { get; set; } = string.Empty;
    public string TitleEn { get; set; } = string.Empty;
    public string SubtitleId { get; set; } = string.Empty;
    public string SubtitleEn { get; set; } = string.Empty;
    public string RelativeDesignPath { get; set; } = string.Empty;
    public string FullPath { get; set; } = string.Empty;
    public string RecommendedSpec { get; set; } = "PNG 1920×1080";
    public string BinFilter { get; set; } = string.Empty;
    public int Width { get; set; }
    public int Height { get; set; }
    public bool Exists { get; set; }
}

public sealed class MenuTileAsset
{
    public string TileName { get; set; } = string.Empty;        // e.g. dmmTile_ML
    public string DisplayName { get; set; } = string.Empty;     // e.g. Master League
    public string CategoryAlias { get; set; } = string.Empty;   // e.g. ML
    public string CompiledPngPath { get; set; } = string.Empty; // assets\tiles_all_42\dmmTile_ML.png
    public string? CustomPhotoPath { get; set; }                // assets\custom_photos\...
    public bool HasCustomOverride => !string.IsNullOrEmpty(CustomPhotoPath);
    public double FocusX { get; set; } = 0.65;
    public double FocusY { get; set; } = 0.35;
}

public sealed class VideoAssetInfo
{
    public string Target { get; set; } = "pv";                  // "pv" or "wepes_ci"
    public string OutputUsmRelative { get; set; } = string.Empty;
    public string SourceMp4Path { get; set; } = string.Empty;
    public bool SourceExists { get; set; }
    public bool CompiledUsmExists { get; set; }
    public long CompiledUsmBytes { get; set; }
}
