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
    public string SizeFormatted => FileSizeBytes <= 0 ? "—" : $"{FileSizeBytes / 1024.0 / 1024.0:0.00} MB";
    public string Tag => IsOurMod ? "Football Club UI Mod" : IsT99Patch ? "T99 Patch" : "External CPK";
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
