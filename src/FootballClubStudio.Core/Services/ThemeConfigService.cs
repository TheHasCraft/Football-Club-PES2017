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

    public sealed record BuiltInPresetMeta(string Id, string DisplayName, string Subtitle, AccentPalette Palette);

    public static readonly BuiltInPresetMeta[] BuiltInPresets =
    [
        new("FC_Green",        "Football Club Green", "Default signature",    new() { AccentPrimary = "#11E86A", AccentVolt = "#16FF6E", AccentEmerald = "#0F9A4E", AccentEmeraldDeep = "#0B562E" }),
        new("FC_Cyan",         "Broadcast Cyan",      "Cool studio tone",     new() { AccentPrimary = "#14D8E8", AccentVolt = "#22F2FF", AccentEmerald = "#0E8E9E", AccentEmeraldDeep = "#0A4C58" }),
        new("FC_Gold",         "Ultimate Gold",       "Championship edition", new() { AccentPrimary = "#F2C438", AccentVolt = "#FFD64D", AccentEmerald = "#B38A1E", AccentEmeraldDeep = "#5E480E" }),
        new("UCL_Blue",        "Champions Blue",      "European night",       new() { AccentPrimary = "#3B82F6", AccentVolt = "#60A5FA", AccentEmerald = "#2563EB", AccentEmeraldDeep = "#1E3A8A" }),
        new("Premier_Purple",  "Premier Violet",      "Broadcast royal",      new() { AccentPrimary = "#8B5CF6", AccentVolt = "#A78BFA", AccentEmerald = "#6D28D9", AccentEmeraldDeep = "#3B1373" }),
        new("LaLiga_Coral",    "LaLiga Coral",        "Matchday vibrant",     new() { AccentPrimary = "#FF4B44", AccentVolt = "#FF736E", AccentEmerald = "#CC2E28", AccentEmeraldDeep = "#6B1714" }),
        new("Crimson_Derby",   "Derby Crimson",       "Classic stadium red",  new() { AccentPrimary = "#E11D48", AccentVolt = "#FB3E68", AccentEmerald = "#9F1239", AccentEmeraldDeep = "#560920" }),
        new("Volta_Orange",    "Volta Amber",         "Street energy",        new() { AccentPrimary = "#F97316", AccentVolt = "#FB923C", AccentEmerald = "#C2410C", AccentEmeraldDeep = "#662308" }),
        new("Platinum_Silver", "Platinum Mono",       "Stealth minimal",      new() { AccentPrimary = "#E2E8F0", AccentVolt = "#F8FAFC", AccentEmerald = "#94A3B8", AccentEmeraldDeep = "#475569" }),
    ];

    public static bool IsBuiltInPreset(string id) =>
        BuiltInPresets.Any(p => p.Id.Equals(id, StringComparison.OrdinalIgnoreCase));

    public static (string DisplayName, string Subtitle) GetPresetDisplay(string id)
    {
        var hit = BuiltInPresets.FirstOrDefault(p => p.Id.Equals(id, StringComparison.OrdinalIgnoreCase));
        if (hit is not null) return (hit.DisplayName, hit.Subtitle);
        if (id.Equals("FC_Custom", StringComparison.OrdinalIgnoreCase)) return ("Custom Hex", "Quick custom color");
        return (id.Replace('_', ' '), "Custom profile");
    }

    public static void EnsureBuiltInPresets(ThemeConfig cfg)
    {
        foreach (var p in BuiltInPresets)
            cfg.Presets.TryAdd(p.Id, p.Palette);
    }

    public ThemeConfig Load(string modRoot)
    {
        string path = GetConfigPath(modRoot);
        if (!File.Exists(path))
        {
            var fresh = new ThemeConfig();
            EnsureBuiltInPresets(fresh);
            return fresh;
        }

        string json = File.ReadAllText(path);
        var cfg = JsonSerializer.Deserialize<ThemeConfig>(json, JsonOpts) ?? new ThemeConfig();
        EnsureBuiltInPresets(cfg);
        return cfg;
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
