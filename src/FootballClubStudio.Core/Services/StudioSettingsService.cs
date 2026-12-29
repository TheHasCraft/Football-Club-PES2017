using System.Text.Json;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

public sealed class StudioSettingsService
{
    private static readonly JsonSerializerOptions JsonOpts = new() { WriteIndented = true };

    private readonly string _settingsPath;

    public StudioSettingsService(string? customPath = null)
    {
        if (!string.IsNullOrWhiteSpace(customPath))
        {
            _settingsPath = customPath;
        }
        else
        {
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            _settingsPath = Path.Combine(appData, "FootballClubModStudio", "studio_settings.json");
        }
    }

    public StudioSettings Load()
    {
        StudioSettings settings;
        try
        {
            if (File.Exists(_settingsPath))
            {
                string json = File.ReadAllText(_settingsPath);
                settings = JsonSerializer.Deserialize<StudioSettings>(json, JsonOpts) ?? new StudioSettings();
            }
            else
            {
                settings = new StudioSettings();
            }
        }
        catch
        {
            settings = new StudioSettings();
        }

        settings.ModRootPath = WorkspaceLocator.DetectModRoot(settings.ModRootPath);
        settings.GameInstallPath = WorkspaceLocator.DetectGameInstallPath(settings.GameInstallPath);
        return settings;
    }

    public void Save(StudioSettings settings)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(_settingsPath)!);
        File.WriteAllText(_settingsPath, JsonSerializer.Serialize(settings, JsonOpts));
    }
}
