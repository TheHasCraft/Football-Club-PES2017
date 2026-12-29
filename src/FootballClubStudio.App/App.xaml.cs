using System.Windows;
using System.Windows.Media;
using FootballClubStudio.Core.Services;

namespace FootballClubStudio.App;

public partial class App : Application
{
    protected override void OnStartup(StartupEventArgs e)
    {
        for (int i = 0; i < e.Args.Length - 1; i++)
        {
            if (e.Args[i].Equals("--import-zip", StringComparison.OrdinalIgnoreCase))
            {
                var settings = new StudioSettingsService().Load();
                var presetSvc = new PresetLibraryService();
                presetSvc.ImportScoreboardZip(settings.ModRootPath, e.Args[i + 1]);
                Shutdown(0);
                return;
            }
        }
        base.OnStartup(e);
    }

    public static void UpdateStudioAccent(string primaryHex, string deepHex)
    {
        try
        {
            if (Current?.Resources is null) return;
            var primary = (Color)ColorConverter.ConvertFromString(primaryHex);
            var deep = (Color)ColorConverter.ConvertFromString(deepHex);
            Current.Resources["StudioAccentBrush"] = new SolidColorBrush(primary);
            Current.Resources["StudioAccentDarkBrush"] = new SolidColorBrush(deep);
        }
        catch { }
    }
}
