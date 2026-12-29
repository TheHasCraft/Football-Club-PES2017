namespace FootballClubStudio.Core.Models;

public sealed class GameEnvironmentStatus
{
    public string ModRootPath { get; set; } = string.Empty;
    public string GameInstallPath { get; set; } = string.Empty;
    public bool ModRootValid { get; set; }
    public bool GameDirValid { get; set; }
    public bool HasVanillaDataDir { get; set; }
    public bool HasBackupTemplates { get; set; }
    public bool HasNodeJs { get; set; }
    public string NodeVersion { get; set; } = string.Empty;
    public bool HasFfmpeg { get; set; }
    public string FfmpegPath { get; set; } = string.Empty;
    public bool DeployedCpkExists { get; set; }
    public long DeployedCpkBytes { get; set; }
    public DateTime? DeployedCpkUpdatedAt { get; set; }
    public int LiveStagingFileCount { get; set; }
    public DpFileListHealth DpHealth { get; set; } = new();
    public bool HasCustomMenuSfx { get; set; }
}
