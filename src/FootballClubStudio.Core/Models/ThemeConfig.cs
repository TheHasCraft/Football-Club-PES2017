using System.Text.Json;
using System.Text.Json.Serialization;

namespace FootballClubStudio.Core.Models;

public sealed class ThemeConfig
{
    [JsonPropertyName("version")]
    public string Version { get; set; } = "2.0";

    [JsonPropertyName("preset")]
    public string Preset { get; set; } = "FC_Green";

    [JsonPropertyName("brand")]
    public BrandConfig Brand { get; set; } = new();

    [JsonPropertyName("colors")]
    public ThemeColors Colors { get; set; } = new();

    [JsonPropertyName("presets")]
    public Dictionary<string, AccentPalette> Presets { get; set; } = new()
    {
        ["FC_Green"]        = new() { AccentPrimary = "#11E86A", AccentVolt = "#16FF6E", AccentEmerald = "#0F9A4E", AccentEmeraldDeep = "#0B562E" },
        ["FC_Cyan"]         = new() { AccentPrimary = "#14D8E8", AccentVolt = "#22F2FF", AccentEmerald = "#0E8E9E", AccentEmeraldDeep = "#0A4C58" },
        ["FC_Gold"]         = new() { AccentPrimary = "#F2C438", AccentVolt = "#FFD64D", AccentEmerald = "#B38A1E", AccentEmeraldDeep = "#5E480E" },
        ["UCL_Blue"]        = new() { AccentPrimary = "#3B82F6", AccentVolt = "#60A5FA", AccentEmerald = "#2563EB", AccentEmeraldDeep = "#1E3A8A" },
        ["Premier_Purple"]  = new() { AccentPrimary = "#8B5CF6", AccentVolt = "#A78BFA", AccentEmerald = "#6D28D9", AccentEmeraldDeep = "#3B1373" },
        ["LaLiga_Coral"]    = new() { AccentPrimary = "#FF4B44", AccentVolt = "#FF736E", AccentEmerald = "#CC2E28", AccentEmeraldDeep = "#6B1714" },
        ["Crimson_Derby"]   = new() { AccentPrimary = "#E11D48", AccentVolt = "#FB3E68", AccentEmerald = "#9F1239", AccentEmeraldDeep = "#560920" },
        ["Volta_Orange"]    = new() { AccentPrimary = "#F97316", AccentVolt = "#FB923C", AccentEmerald = "#C2410C", AccentEmeraldDeep = "#662308" },
        ["Platinum_Silver"] = new() { AccentPrimary = "#E2E8F0", AccentVolt = "#F8FAFC", AccentEmerald = "#94A3B8", AccentEmeraldDeep = "#475569" },
    };

    [JsonExtensionData]
    public Dictionary<string, JsonElement>? ExtensionData { get; set; }

    public AccentPalette GetActiveAccent()
    {
        if (Presets.TryGetValue(Preset, out var pal))
            return pal;
        return new AccentPalette
        {
            AccentPrimary = Colors.AccentPrimary,
            AccentVolt = Colors.AccentVolt,
            AccentEmerald = Colors.AccentEmerald,
            AccentEmeraldDeep = Colors.AccentEmeraldDeep
        };
    }
}

public sealed class BrandConfig
{
    [JsonPropertyName("name")]
    public string Name { get; set; } = "FOOTBALL CLUB";

    [JsonPropertyName("gameName")]
    public string GameName { get; set; } = "Football Club";

    [JsonPropertyName("gameNameUpper")]
    public string GameNameUpper { get; set; } = "FOOTBALL CLUB";

    [JsonPropertyName("titleCopyright")]
    public string TitleCopyright { get; set; } = "© TheHasCraft";

    [JsonPropertyName("hideTitleVersion")]
    public bool HideTitleVersion { get; set; } = true;

    [JsonPropertyName("tvBugDefault")]
    public string TvBugDefault { get; set; } = "PESN";

    [JsonPropertyName("scoreboardPreset")]
    public string ScoreboardPreset { get; set; } = "fc_stacked";

    [JsonPropertyName("transitionPreset")]
    public string TransitionPreset { get; set; } = "fc_ribbon";

    [JsonPropertyName("sfxProfile")]
    public string SfxProfile { get; set; } = "pes2006"; // "pes2006" | "ps5" | "vanilla"

    [JsonPropertyName("compeChampTitle")]
    public string CompeChampTitle { get; set; } = "FOOTBALL CLUB";

    [JsonPropertyName("compeChampSub")]
    public string CompeChampSub { get; set; } = "CHAMPIONSHIP";

    [JsonPropertyName("compeClubSub")]
    public string CompeClubSub { get; set; } = "CLUB OPEN";

    [JsonPropertyName("compeNationalSub")]
    public string CompeNationalSub { get; set; } = "INTERNATIONAL OPEN";

    [JsonPropertyName("compeCupSub")]
    public string CompeCupSub { get; set; } = "CHAMPIONS CUP";

    [JsonExtensionData]
    public Dictionary<string, JsonElement>? ExtensionData { get; set; }
}

public sealed class ThemeColors
{
    [JsonPropertyName("accentPrimary")]
    public string AccentPrimary { get; set; } = "#11E86A";

    [JsonPropertyName("accentVolt")]
    public string AccentVolt { get; set; } = "#16FF6E";

    [JsonPropertyName("accentEmerald")]
    public string AccentEmerald { get; set; } = "#0F9A4E";

    [JsonPropertyName("accentEmeraldDeep")]
    public string AccentEmeraldDeep { get; set; } = "#0B562E";

    [JsonPropertyName("obsidian")]
    public string Obsidian { get; set; } = "#0D1014";

    [JsonPropertyName("obsidianCard")]
    public string ObsidianCard { get; set; } = "#111317";

    [JsonPropertyName("obsidianSlate")]
    public string ObsidianSlate { get; set; } = "#161E28";

    [JsonPropertyName("silver")]
    public string Silver { get; set; } = "#DCE6F2";

    [JsonPropertyName("white")]
    public string White { get; set; } = "#FFFFFF";

    [JsonPropertyName("crimson")]
    public string Crimson { get; set; } = "#EE2B3B";

    [JsonPropertyName("amber")]
    public string Amber { get; set; } = "#FFE01B";

    [JsonPropertyName("darkNavyText")]
    public string DarkNavyText { get; set; } = "#09121E";

    [JsonExtensionData]
    public Dictionary<string, JsonElement>? ExtensionData { get; set; }
}

public sealed class AccentPalette
{
    [JsonPropertyName("accentPrimary")]
    public string AccentPrimary { get; set; } = "#11E86A";

    [JsonPropertyName("accentVolt")]
    public string AccentVolt { get; set; } = "#16FF6E";

    [JsonPropertyName("accentEmerald")]
    public string AccentEmerald { get; set; } = "#0F9A4E";

    [JsonPropertyName("accentEmeraldDeep")]
    public string AccentEmeraldDeep { get; set; } = "#0B562E";
}
