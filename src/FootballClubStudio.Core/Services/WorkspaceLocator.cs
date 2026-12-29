using Microsoft.Win32;

namespace FootballClubStudio.Core.Services;

public static class WorkspaceLocator
{
    public static string DetectModRoot(string? preferred = null)
    {
        // Portable-First: if assets/ + pipeline/ sit directly beside FootballClubStudio.exe, use that self-contained folder!
        string exeDir = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        if (IsValidModRoot(exeDir))
            return exeDir;

        if (!string.IsNullOrWhiteSpace(preferred) && IsValidModRoot(preferred))
            return preferred;

        // Walk upward from current executable & working directory (developer src/ layout)
        string[] seeds = [AppContext.BaseDirectory, Directory.GetCurrentDirectory()];
        foreach (string seed in seeds)
        {
            var dir = new DirectoryInfo(seed);
            for (int depth = 0; depth < 8 && dir is not null; depth++)
            {
                if (IsValidModRoot(dir.FullName))
                    return dir.FullName;
                dir = dir.Parent;
            }
        }

        string fallback = @"D:\G A M E\PES2017_UI_Mod";
        return Directory.Exists(fallback) ? fallback : Directory.GetCurrentDirectory();
    }

    public static bool IsValidModRoot(string path)
    {
        if (string.IsNullOrWhiteSpace(path) || !Directory.Exists(path)) return false;
        return File.Exists(WorkspacePaths.ThemeConfigPath(path))
            && Directory.Exists(WorkspacePaths.PipelineDir(path));
    }

    public static string DetectGameInstallPath(string? preferred = null)
    {
        if (!string.IsNullOrWhiteSpace(preferred) && IsValidGameDir(preferred))
            return preferred;

        string[] candidates =
        [
            @"D:\G A M E\Pro Evolution Soccer 2017",
            @"C:\Program Files (x86)\Pro Evolution Soccer 2017",
            @"C:\Program Files (x86)\Steam\steamapps\common\Pro Evolution Soccer 2017",
            @"D:\Games\Pro Evolution Soccer 2017",
            @"C:\Games\Pro Evolution Soccer 2017"
        ];

        foreach (string c in candidates)
        {
            if (IsValidGameDir(c)) return c;
        }

        // Check Windows Registry (Konami PES 2017 install key)
        string[] regPaths =
        [
            @"SOFTWARE\WOW6432Node\KONAMI\PES2017",
            @"SOFTWARE\KONAMI\PES2017"
        ];
        foreach (string rp in regPaths)
        {
            try
            {
                using var key = Registry.LocalMachine.OpenSubKey(rp);
                if (key?.GetValue("installdir") is string regDir && IsValidGameDir(regDir))
                    return regDir;
            }
            catch { }
        }

        return @"D:\G A M E\Pro Evolution Soccer 2017";
    }

    public static bool IsValidGameDir(string path)
    {
        if (string.IsNullOrWhiteSpace(path) || !Directory.Exists(path)) return false;
        return File.Exists(Path.Combine(path, "PES2017.exe"))
            || Directory.Exists(Path.Combine(path, "Data"));
    }

    public static string? FindExecutableOnPath(string exeName, params string[] extraCandidates)
    {
        foreach (string extra in extraCandidates)
        {
            if (!string.IsNullOrWhiteSpace(extra) && File.Exists(extra))
                return extra;
        }

        string pathEnv = Environment.GetEnvironmentVariable("PATH") ?? string.Empty;
        foreach (string dir in pathEnv.Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries))
        {
            try
            {
                string full = Path.Combine(dir.Trim(), exeName);
                if (File.Exists(full)) return full;
            }
            catch { }
        }
        return null;
    }
}
