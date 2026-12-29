using System.Diagnostics;
using FootballClubStudio.Core.Binary;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

public sealed class EnvironmentProbeService
{
    public GameEnvironmentStatus Probe(string modRoot, string gameInstallDir)
    {
        var status = new GameEnvironmentStatus
        {
            ModRootPath = modRoot,
            GameInstallPath = gameInstallDir,
            ModRootValid = WorkspaceLocator.IsValidModRoot(modRoot),
            GameDirValid = WorkspaceLocator.IsValidGameDir(gameInstallDir),
            HasVanillaDataDir = Directory.Exists(Path.Combine(gameInstallDir, "Data")),
            HasBackupTemplates = Directory.Exists(Path.Combine(modRoot, "workspace", "vanilla_backup")),
        };

        string liveDir = Path.Combine(modRoot, "workspace", "staging");
        if (Directory.Exists(liveDir))
        {
            status.LiveStagingFileCount = Directory.GetFiles(liveDir, "*", SearchOption.AllDirectories).Length;
            status.HasCustomMenuSfx = File.Exists(Path.Combine(liveDir, "common", "sound", "menu", "acb", "SE_System.acb"));
        }

        string downloadDir = Path.Combine(gameInstallDir, "download");
        string deployedCpk = Path.Combine(downloadDir, "FootballClub_UI_Mod.cpk");
        if (File.Exists(deployedCpk))
        {
            var fi = new FileInfo(deployedCpk);
            status.DeployedCpkExists = true;
            status.DeployedCpkBytes = fi.Length;
            status.DeployedCpkUpdatedAt = fi.LastWriteTime;
        }

        if (Directory.Exists(downloadDir))
        {
            var (_, _, health) = DpFileListBinary.ReadFromDownloadFolder(downloadDir);
            status.DpHealth = health;
        }

        string? nodeExe = WorkspaceLocator.FindExecutableOnPath("node.exe");
        status.HasNodeJs = nodeExe is not null;
        if (nodeExe is not null)
        {
            status.NodeVersion = TryRunShortCommand(nodeExe, "-v");
        }

        string wingetFfmpeg = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Microsoft", "WinGet", "Links", "ffmpeg.exe");
        string bundledFfmpeg = Path.Combine(AppContext.BaseDirectory, "bin", "ffmpeg.exe");
        string? ffmpeg = WorkspaceLocator.FindExecutableOnPath("ffmpeg.exe", bundledFfmpeg, wingetFfmpeg);
        status.HasFfmpeg = ffmpeg is not null;
        status.FfmpegPath = ffmpeg ?? string.Empty;

        return status;
    }

    private static string TryRunShortCommand(string exe, string args)
    {
        try
        {
            using var p = Process.Start(new ProcessStartInfo
            {
                FileName = exe,
                Arguments = args,
                RedirectStandardOutput = true,
                UseShellExecute = false,
                CreateNoWindow = true
            });
            if (p is null) return string.Empty;
            string output = p.StandardOutput.ReadToEnd().Trim();
            p.WaitForExit(2000);
            return output;
        }
        catch
        {
            return string.Empty;
        }
    }
}
