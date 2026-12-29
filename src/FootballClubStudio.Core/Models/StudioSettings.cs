namespace FootballClubStudio.Core.Models;

public sealed class StudioSettings
{
    public string Language { get; set; } = "id"; // "id" or "en"
    public string ModRootPath { get; set; } = string.Empty;
    public string GameInstallPath { get; set; } = string.Empty;
    public bool SkipMenuSfx { get; set; } = false;
    public bool GeneratePreviewSheet { get; set; } = false;
    public bool AutoDeployToGame { get; set; } = true;
    public bool KeepModAtBottomOfDpFileList { get; set; } = true;
    public uint DpFileListDlcCode { get; set; } = 0; // 0 = No DLC (T99 v21 standard)
    public Dictionary<string, TileFocusOverride> TileFocusOverrides { get; set; } = new();
}

public sealed class TileFocusOverride
{
    public double FocusX { get; set; } = 0.65;
    public double FocusY { get; set; } = 0.35;
}
