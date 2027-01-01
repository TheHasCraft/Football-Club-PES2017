namespace FootballClubStudio.Core.Models;

public sealed class DpFileListEntry
{
    public string FileName { get; set; } = string.Empty;
    public bool IsEnabled { get; set; } = true;
    public long FileSizeBytes { get; set; }
    public bool ExistsOnDisk { get; set; }
    public bool IsOurMod => FileName.Equals("FootballClub_UI_Mod.cpk", StringComparison.OrdinalIgnoreCase);
    public bool IsT99Patch => FileName.StartsWith("t99", StringComparison.OrdinalIgnoreCase)
                           || FileName.StartsWith("v21_", StringComparison.OrdinalIgnoreCase);
    public string SizeFormatted => FileSizeBytes <= 0
        ? "—"
        : FileSizeBytes >= 1024L * 1024L * 1024L
            ? $"{FileSizeBytes / 1024.0 / 1024.0 / 1024.0:0.00} GB"
            : $"{FileSizeBytes / 1024.0 / 1024.0:0.00} MB";

    public string Tag
    {
        get
        {
            if (IsOurMod) return "Football Club UI Mod";
            if (IsT99Patch) return "T99 Patch";
            string low = FileName.ToLowerInvariant();
            if (low.Contains("stadium") || low.Contains("turf") || low.Contains("pitch")) return "Stadium Pack";
            if (low.Contains("kit") || low.Contains("uni")) return "Kit Pack";
            if (low.Contains("face") || low.Contains("hair")) return "Face Pack";
            if (low.Contains("ball")) return "Ball Pack";
            if (low.Contains("boot") || low.Contains("glove")) return "Boots / Gloves";
            if (low.Contains("score") || low.Contains("menu") || low.Contains("graphic") || low.Contains("ui")) return "Graphics / UI";
            return "External CPK";
        }
    }
}

public sealed class DpFileListHealth
{
    public bool HasDpFileList { get; set; }
    public bool IsOurModRegistered { get; set; }
    public bool IsOurModAtBottom { get; set; }
    public int OurModPosition { get; set; } // 1-based, 0 if missing
    public int TotalActiveCpks { get; set; }
    public bool DetectedT99Patch { get; set; }
    public uint DlcCode { get; set; }
}
