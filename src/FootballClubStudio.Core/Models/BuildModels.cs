namespace FootballClubStudio.Core.Models;

[Flags]
public enum DirtyAssetFlags
{
    None                = 0,
    StringsAndTitle     = 1 << 0,
    ThemeColors         = 1 << 1,
    CoreArtwork         = 1 << 2,
    MenuTiles           = 1 << 3,
    BroadcastScoreboard = 1 << 4,
    PlayerCard          = 1 << 5,
    MenuSfx             = 1 << 6,
    Videos              = 1 << 7,
    TransitionWipe      = 1 << 8,
    FullRebuild         = 1 << 9,
    MatchBalls          = 1 << 10
}

public sealed class BuildRequest
{
    public DirtyAssetFlags DirtyFlags { get; set; } = DirtyAssetFlags.None;
    public bool ForceFullRebuild { get; set; } = false;
    public string ThemePreset { get; set; } = "FC_Green";
    public string TvBug { get; set; } = "PESN";
    public string ScoreboardPresetId { get; set; } = "fc_stacked";
    public string TransitionPresetId { get; set; } = "fc_ribbon";
    public string SfxProfile { get; set; } = "pes2006";
    public bool SkipMenuSfx { get; set; } = false;
    public bool RebuildVideos { get; set; } = false;
    public bool GeneratePreview { get; set; } = false;
    public bool DeployToGame { get; set; } = true;
    public List<string> CoreArtworkBinFilters { get; set; } = new();
}

public sealed class BuildProgressUpdate
{
    public int Percent { get; set; }
    public string StageLabel { get; set; } = string.Empty;
    public string LogLine { get; set; } = string.Empty;
    public bool IsError { get; set; }
    public bool IsSuccess { get; set; }
}

public sealed class BuildResult
{
    public bool Success { get; set; }
    public string Summary { get; set; } = string.Empty;
    public TimeSpan Elapsed { get; set; }
    public int PackedFileCount { get; set; }
    public long PackedCpkBytes { get; set; }
    public bool UsedNativeFastPath { get; set; }
}
