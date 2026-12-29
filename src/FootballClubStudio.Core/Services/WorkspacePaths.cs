namespace FootballClubStudio.Core.Services;

/// <summary>
/// Single source of truth for the standardized Football Club Studio workspace layout:
///   assets/                    -> design artwork, theme_config.json, presets/, tiles, intro videos
///   pipeline/                  -> PowerShell & Node.js composers/patchers/media compilers
///   workspace/vanilla_backup/  -> read-only extracted PES 2017 vanilla templates (gitignored)
///   workspace/staging/         -> assembled live mod files prior to CPK packing (gitignored)
///   workspace/output/          -> compiled FootballClub_UI_Mod.cpk & contact sheet (gitignored)
/// </summary>
public static class WorkspacePaths
{
    public static string AssetsDir(string modRoot) => Path.Combine(modRoot, "assets");
    public static string PipelineDir(string modRoot) => Path.Combine(modRoot, "pipeline");
    public static string VanillaBackupDir(string modRoot) => Path.Combine(modRoot, "workspace", "vanilla_backup");
    public static string StagingDir(string modRoot) => Path.Combine(modRoot, "workspace", "staging");
    public static string OutputDir(string modRoot) => Path.Combine(modRoot, "workspace", "output");
    public static string OutputCpkPath(string modRoot) => Path.Combine(modRoot, "workspace", "output", "FootballClub_UI_Mod.cpk");
    public static string ThemeConfigPath(string modRoot) => Path.Combine(modRoot, "assets", "theme_config.json");
}
