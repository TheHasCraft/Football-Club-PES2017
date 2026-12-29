namespace FootballClubStudio.Core.Models;

public sealed class ScoreboardPresetInfo
{
    public string Id { get; set; } = "fc_stacked";
    public string Name { get; set; } = "Football Club Official";
    public string Category { get; set; } = "Official";
    public bool IsBuiltIn { get; set; }
    public string FolderPath { get; set; } = string.Empty;
    public int FileCount { get; set; }
    public string AccentHex { get; set; } = "#11E86A";
    public bool SupportsLiveTvOverlay { get; set; }
    public string PairedTransitionId { get; set; } = "fc_ribbon";
    public string PairedTransitionName { get; set; } = "Football Club 60fps Ribbon";
    public string BuiltInTvBugLabel { get; set; } = "Custom Live TV";
}

public sealed class TransitionPresetInfo
{
    public string Id { get; set; } = "fc_ribbon";
    public string Name { get; set; } = "Football Club 60fps Ribbon";
    public string Category { get; set; } = "Official";
    public bool IsBuiltIn { get; set; }
    public string FolderPath { get; set; } = string.Empty;
    public string PrimaryUsmPath { get; set; } = string.Empty;
    public long FileSizeBytes { get; set; }
    public string SizeFormatted => FileSizeBytes <= 0 ? "—" : $"{FileSizeBytes / 1024.0 / 1024.0:0.00} MB";
}

public sealed class PresetImportResult
{
    public int ScoreboardsImported { get; set; }
    public int TransitionsImported { get; set; }
    public int BlockedConflictFiles { get; set; }
    public List<string> ImportedNames { get; set; } = new();
}
