using System.Text.Encodings.Web;
using System.Text.Json;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Services;

public sealed class ThemeConfigService
{
    private static readonly JsonSerializerOptions JsonOpts = new()
    {
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true
    };

    public string GetConfigPath(string modRoot) => Path.Combine(modRoot, "assets", "theme_config.json");

    public ThemeConfig Load(string modRoot)
    {
        string path = GetConfigPath(modRoot);
        if (!File.Exists(path))
            return new ThemeConfig();

        string json = File.ReadAllText(path);
        return JsonSerializer.Deserialize<ThemeConfig>(json, JsonOpts) ?? new ThemeConfig();
    }

    public void Save(string modRoot, ThemeConfig config)
    {
        string path = GetConfigPath(modRoot);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        string json = JsonSerializer.Serialize(config, JsonOpts);
        File.WriteAllText(path, json);
    }

    public void ExportProfile(string targetJsonPath, ThemeConfig config)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(targetJsonPath)!);
        File.WriteAllText(targetJsonPath, JsonSerializer.Serialize(config, JsonOpts));
    }

    public ThemeConfig ImportProfile(string sourceJsonPath)
    {
        string json = File.ReadAllText(sourceJsonPath);
        return JsonSerializer.Deserialize<ThemeConfig>(json, JsonOpts)
            ?? throw new InvalidDataException("Invalid theme profile JSON.");
    }

    public static void ApplyPreset(ThemeConfig config, string presetName)
    {
        config.Preset = presetName;
        if (config.Presets.TryGetValue(presetName, out var pal))
        {
            config.Colors.AccentPrimary = pal.AccentPrimary;
            config.Colors.AccentVolt = pal.AccentVolt;
            config.Colors.AccentEmerald = pal.AccentEmerald;
            config.Colors.AccentEmeraldDeep = pal.AccentEmeraldDeep;
        }
    }

    public static AccentPalette DerivePaletteFromPrimaryHex(string primaryHex)
    {
        string clean = NormalizeHex(primaryHex);
        int r = Convert.ToInt32(clean[1..3], 16);
        int g = Convert.ToInt32(clean[3..5], 16);
        int b = Convert.ToInt32(clean[5..7], 16);

        static string ToHex(int cr, int cg, int cb) =>
            $"#{Math.Clamp(cr, 0, 255):X2}{Math.Clamp(cg, 0, 255):X2}{Math.Clamp(cb, 0, 255):X2}";

        string volt = ToHex((int)(r * 1.12 + 12), (int)(g * 1.12 + 12), (int)(b * 1.12 + 12));
        string mid  = ToHex((int)(r * 0.68), (int)(g * 0.68), (int)(b * 0.68));
        string deep = ToHex((int)(r * 0.36), (int)(g * 0.36), (int)(b * 0.36));

        return new AccentPalette
        {
            AccentPrimary = clean,
            AccentVolt = volt,
            AccentEmerald = mid,
            AccentEmeraldDeep = deep
        };
    }

    public static string NormalizeHex(string? hex)
    {
        if (string.IsNullOrWhiteSpace(hex)) return "#11E86A";
        string s = hex.Trim().TrimStart('#');
        if (s.Length == 8) s = s[2..]; // strip alpha AARRGGBB -> RRGGBB
        if (s.Length != 6 || !int.TryParse(s, System.Globalization.NumberStyles.HexNumber, null, out _))
            return "#11E86A";
        return "#" + s.ToUpperInvariant();
    }
}
