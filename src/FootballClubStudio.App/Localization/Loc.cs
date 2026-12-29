using System.ComponentModel;

namespace FootballClubStudio.App.Localization;

/// <summary>
/// Clean, jargon-free, zero-emoji Dual-Language (ID / EN) Localization Provider.
/// </summary>
public sealed class Loc : INotifyPropertyChanged
{
    public static Loc Instance { get; } = new();

    private string _lang = "id";
    public string CurrentLanguage => _lang;
    public string CurrentLanguageCode => _lang.ToUpperInvariant();
    public string CurrentLanguageName => _lang == "en" ? "English" : "Bahasa Indonesia";
    public bool IsIndonesian => _lang == "id";
    public bool IsEnglish => _lang == "en";

    public event PropertyChangedEventHandler? PropertyChanged;

    public string this[string key]
    {
        get
        {
            var dict = _lang == "en" ? En : Id;
            if (dict.TryGetValue(key, out string? val)) return val;
            if (En.TryGetValue(key, out string? fb)) return fb;
            return key;
        }
    }

    public void SetLanguage(string lang)
    {
        string normalized = lang.Equals("en", StringComparison.OrdinalIgnoreCase) ? "en" : "id";
        if (_lang == normalized) return;
        _lang = normalized;
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs("Item[]"));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(CurrentLanguage)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(CurrentLanguageCode)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(CurrentLanguageName)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsIndonesian)));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(IsEnglish)));
    }

    private static readonly Dictionary<string, string> Id = new()
    {
        // Shell & Navigation (5 Focused Studio Modules)
        ["AppTitle"] = "Football Club Studio",
        ["NavGroupWorkspace"] = "WORKSPACE",
        ["NavGroupCustomize"] = "KUSTOMISASI",
        ["NavGroupRelease"] = "DEPLOY",
        ["NavOverview"] = "Ringkasan",
        ["NavAppearance"] = "Tampilan & Tile",
        ["NavMatchday"] = "Matchday & Preset",
        ["NavMedia"] = "Video & Audio",
        ["NavDeploy"] = "Deploy & Urutan",
        ["StatusUnsaved"] = "Perubahan tertunda",
        ["StatusSynced"] = "Siap dimainkan",
        ["BtnBuild"] = "Build Mod",
        ["BtnFullBuild"] = "Rebuild Penuh",
        ["BtnRefresh"] = "Segarkan",
        ["BtnBrowse"] = "Pilih...",
        ["BtnSave"] = "Simpan",

        // 1. Overview
        ["OvTitle"] = "Ringkasan Studio",
        ["OvSub"] = "Kelola instalasi PES 2017, paket aktif, dan profil tema dalam satu tempat.",
        ["OvActiveSetup"] = "Konfigurasi Aktif",
        ["OvModPackage"] = "Paket Mod",
        ["OvLoadOrder"] = "Urutan Prioritas",
        ["OvThemeColor"] = "Warna Tema",
        ["OvScoreboard"] = "Scoreboard",
        ["OvTransition"] = "Transisi Replay",
        ["OvFolders"] = "Lokasi Folder",
        ["OvModFolder"] = "Folder Workspace",
        ["OvGameFolder"] = "Folder PES 2017",
        ["OvOpenGame"] = "Buka Folder Game",
        ["OvOpenPreview"] = "Lihat Contact Sheet",
        ["OvProfiles"] = "Profil Tema",
        ["OvImportJson"] = "Impor Profil",
        ["OvExportJson"] = "Ekspor Profil",
        ["OvSafeNote"] = "Mode Pure-CPK aktif — folder Data dan PES2017.exe asli tidak pernah dimodifikasi.",
        ["OvCardTitleScreen"] = "Title Screen",
        ["OvCardScoreboard"] = "Scoreboard Aktif",
        ["OvCardWipe"] = "Transisi Replay",
        ["OvCardPlayerCard"] = "Kartu Pemain",
        ["OvCardPlayerCardSub"] = "Ultimate Shield Master",

        // 2. Appearance & Tiles
        ["AppPageTitle"] = "Tampilan & Galeri Tile",
        ["AppPageSub"] = "Atur palet warna, latar utama, dan posisi crop untuk 41 tile menu.",
        ["TabThemeTitle"] = "Tema & Title Screen",
        ["TabCoreArt"] = "Gambar Utama",
        ["TabMenuTiles"] = "41 Menu Tile",
        ["LblAccentPresets"] = "Palet Warna",
        ["LblCustomHex"] = "Warna Kustom",
        ["BtnApplyColor"] = "Terapkan",
        ["LblTitleOptions"] = "Opsi Title Screen",
        ["LblHideVersion"] = "Sembunyikan teks Version 1.04.01",
        ["LblHideVersionHint"] = "Menyembunyikan label versi di pojok kanan bawah layar awal.",
        ["LblTitlePreviewCaption"] = "Pratinjau langsung menggunakan gambar Title Screen aktif.",
        ["BtnApplyTitleOpt"] = "Simpan & Terapkan",
        ["LblDropHint"] = "Tarik gambar PNG, JPG, atau WEBP ke kartu mana saja untuk menggantinya.",
        ["BtnReplace"] = "Ganti",
        ["SearchTilePlaceholder"] = "Cari tile menu (mis. Master League, UCL, Edit)...",
        ["LblTileInspector"] = "Inspektor Tile",
        ["LblFocusX"] = "Fokus Horizontal",
        ["LblFocusY"] = "Fokus Vertikal",
        ["BtnChoosePhoto"] = "Pilih Foto Kustom",
        ["BtnResetDefault"] = "Kembalikan Bawaan",
        ["BtnRebuildTiles"] = "Terapkan Perubahan Tile",
        ["BadgeCustom"] = "Kustom",

        // 3. Matchday & Presets
        ["MdTitle"] = "Matchday & Preset",
        ["MdSub"] = "Pilih paket siaran TV utuh 1-klik (Scoreboard + Transisi serasi) atau ganti bingkai Kartu Pemain.",
        ["TabBroadcastPacks"] = "Paket Siaran",
        ["TabScoreboard"] = "Paket Siaran",
        ["TabLiveTv"] = "Live TV",
        ["TabTransitions"] = "Transisi In-Game",
        ["TabPlayerCard"] = "Kartu Pemain",
        ["TabStageHud"] = "Tampilan Match",
        ["TabStageWipe"] = "Transisi Replay",
        ["BtnImportPack"] = "Impor Paket (.zip)",
        ["LblImportHint"] = "1 klik memilih Scoreboard + Transisi Replay yang serasi. Mendukung impor paket Sider ZIP secara aman.",
        ["LblTvPreset"] = "Watermark Live TV (Khusus Football Club Official)",
        ["LblTvPresetSub"] = "Pilih 1 dari 10 gaya siaran TV atau unggah logo PNG kustom Anda.",
        ["LblIncludedPack"] = "Isi Paket Siaran",
        ["LblBuiltInTv"] = "Watermark TV",
        ["LblPairedWipe"] = "Transisi Replay",
        ["BtnSyncMenuAccent"] = "Selaraskan Warna Menu",
        ["LblAdvancedWipe"] = "Lanjutan: Ganti Transisi Replay",
        ["BtnResetPackWipe"] = "Reset ke Bawaan Paket",
        ["BtnDeletePresetTooltip"] = "Hapus paket impor ini",
        ["TvModeNone"] = "Tanpa Watermark",
        ["TvModeCustom"] = "Logo Kustom (PNG)",
        ["BtnUploadTvLogo"] = "Pilih Logo PNG...",
        ["LblTvNote"] = "Pastikan Time & Score di Match Screen Settings PES 2017 dalam kondisi ON.",
        ["LblExternalSbNote"] = "Paket liga menggunakan tata letak siaran dan logo TV bawaan otentik.",
        ["BtnApplyMatchday"] = "Terapkan ke Game",
        ["LblCardOvr"] = "Contoh OVR",
        ["LblCardPos"] = "Posisi",
        ["LblCardName"] = "Nama",
        ["BtnReplaceCard"] = "Ganti Frame Kartu...",
        ["BtnCompileCard"] = "Terapkan Kartu Pemain",
        ["LblActive"] = "Aktif",

        // 4. Video & Audio
        ["MediaTitle"] = "Video & Audio",
        ["MediaSub"] = "Pratinjau & ganti video pembuka permainan serta atur efek suara navigasi menu.",
        ["TabVideoIntro"] = "Video Intro Utama",
        ["TabVideoSplash"] = "Opening Splash",
        ["LblIntroVideo"] = "Video Intro Utama",
        ["LblSplashVideo"] = "Video Opening Splash",
        ["LblVideoSource"] = "File Sumber Video",
        ["LblCompiledSize"] = "Ukuran Hasil (.usm)",
        ["BtnPreviewTrim"] = "Pratinjau Potongan",
        ["LblStartSec"] = "Mulai (dtk)",
        ["LblDurSec"] = "Durasi (0 = penuh)",
        ["LblBitrate"] = "Bitrate",
        ["LblMuteAudio"] = "Bisukan suara video",
        ["BtnChooseVideo"] = "Pilih Video...",
        ["BtnEncodeVideo"] = "Compile & Terapkan Video",
        ["LblMenuAudio"] = "Efek Suara Menu",
        ["LblEnableSfx"] = "Gunakan audio menu Football Club / PS5",
        ["LblSfxNote"] = "Matikan jika ingin kembali ke suara menu bawaan PES 2017. Suara stadion tetap utuh.",
        ["BtnApplyAudio"] = "Terapkan Pengaturan Audio",

        // 5. Deploy & Load Order
        ["DepTitle"] = "Deploy & Urutan Load Order",
        ["DepSub"] = "Atur prioritas paket mod agar kompatibel dengan patch seperti T99, lalu build dan deploy.",
        ["LblLoadOrderCard"] = "Urutan Paket Game",
        ["LblLoadOrderRule"] = "Baris paling bawah memiliki prioritas tertinggi.",
        ["BtnAutoFix"] = "Perbaiki Urutan",
        ["BtnSaveOrder"] = "Simpan Urutan",
        ["LblBuildPanel"] = "Opsi Build",
        ["ChkAutoDeploy"] = "Otomatis deploy ke folder download game",
        ["ChkPreviewSheet"] = "Buat gambar pratinjau Contact Sheet",
        ["ChkRebuildVideos"] = "Render ulang video saat Rebuild Penuh",
        ["BtnCancel"] = "Batalkan",
        ["BtnToggleConsole"] = "Log Teknis",
        ["BtnCopyLog"] = "Salin",
        ["BtnClearLog"] = "Bersihkan",
        ["DpGuardOk"] = "Urutan aman — paket mod berada di prioritas paling bawah.",
        ["DpGuardWarnOrder"] = "Paket mod belum di posisi paling bawah dan berpotensi tertimpa patch lain.",
        ["DpGuardWarnMissing"] = "Paket mod belum aktif di daftar load order game.",
    };

    private static readonly Dictionary<string, string> En = new()
    {
        // Shell & Navigation
        ["AppTitle"] = "Football Club Studio",
        ["NavGroupWorkspace"] = "WORKSPACE",
        ["NavGroupCustomize"] = "CUSTOMIZE",
        ["NavGroupRelease"] = "RELEASE",
        ["NavOverview"] = "Overview",
        ["NavAppearance"] = "Appearance & Tiles",
        ["NavMatchday"] = "Matchday & Presets",
        ["NavMedia"] = "Video & Audio",
        ["NavDeploy"] = "Deploy & Load Order",
        ["StatusUnsaved"] = "Pending changes",
        ["StatusSynced"] = "Ready to play",
        ["BtnBuild"] = "Build Mod",
        ["BtnFullBuild"] = "Full Rebuild",
        ["BtnRefresh"] = "Refresh",
        ["BtnBrowse"] = "Browse...",
        ["BtnSave"] = "Save",

        // 1. Overview
        ["OvTitle"] = "Studio Overview",
        ["OvSub"] = "Manage your PES 2017 workspace, active presets, and theme profiles in one place.",
        ["OvActiveSetup"] = "Active Configuration",
        ["OvModPackage"] = "Mod Package",
        ["OvLoadOrder"] = "Load Order",
        ["OvThemeColor"] = "Theme Palette",
        ["OvScoreboard"] = "Scoreboard",
        ["OvTransition"] = "Replay Wipe",
        ["OvFolders"] = "Locations",
        ["OvModFolder"] = "Workspace Folder",
        ["OvGameFolder"] = "PES 2017 Folder",
        ["OvOpenGame"] = "Open Game Folder",
        ["OvOpenPreview"] = "Open Contact Sheet",
        ["OvProfiles"] = "Theme Profiles",
        ["OvImportJson"] = "Import Profile",
        ["OvExportJson"] = "Export Profile",
        ["OvSafeNote"] = "Pure-CPK mode active — original Data folder and PES2017.exe are never modified.",
        ["OvCardTitleScreen"] = "Title Screen",
        ["OvCardScoreboard"] = "Active Scoreboard",
        ["OvCardWipe"] = "Replay Transition",
        ["OvCardPlayerCard"] = "Player Card",
        ["OvCardPlayerCardSub"] = "Ultimate Shield Master",

        // 2. Appearance & Tiles
        ["AppPageTitle"] = "Appearance & Menu Tiles",
        ["AppPageSub"] = "Customize color palette, core backgrounds, and crop framing across all 41 menu tiles.",
        ["TabThemeTitle"] = "Theme & Title Screen",
        ["TabCoreArt"] = "Core Artwork",
        ["TabMenuTiles"] = "41 Menu Tiles",
        ["LblAccentPresets"] = "Color Palettes",
        ["LblCustomHex"] = "Custom Color",
        ["BtnApplyColor"] = "Apply",
        ["LblTitleOptions"] = "Title Screen Options",
        ["LblHideVersion"] = "Hide Version 1.04.01 label",
        ["LblHideVersionHint"] = "Hides the version stamp in the bottom-right corner of the title screen.",
        ["LblTitlePreviewCaption"] = "Live preview rendered from your active Title Screen artwork.",
        ["BtnApplyTitleOpt"] = "Save & Apply",
        ["LblDropHint"] = "Drop any PNG, JPG, or WEBP image directly onto a card to replace it.",
        ["BtnReplace"] = "Replace",
        ["SearchTilePlaceholder"] = "Search menu tiles (e.g. Master League, UCL, Edit)...",
        ["LblTileInspector"] = "Tile Inspector",
        ["LblFocusX"] = "Horizontal Focus",
        ["LblFocusY"] = "Vertical Focus",
        ["BtnChoosePhoto"] = "Choose Custom Photo",
        ["BtnResetDefault"] = "Reset to Default",
        ["BtnRebuildTiles"] = "Apply Tile Changes",
        ["BadgeCustom"] = "Custom",

        // 3. Matchday & Presets
        ["MdTitle"] = "Matchday & Presets",
        ["MdSub"] = "Choose a unified 1-click Broadcast Pack (matched Scoreboard + Replay Wipe) or customize Player Cards.",
        ["TabBroadcastPacks"] = "Broadcast Packs",
        ["TabScoreboard"] = "Broadcast Packs",
        ["TabLiveTv"] = "Live TV",
        ["TabTransitions"] = "Transitions",
        ["TabPlayerCard"] = "Player Card",
        ["TabStageHud"] = "Match HUD",
        ["TabStageWipe"] = "Replay Wipe",
        ["BtnImportPack"] = "Import Pack (.zip)",
        ["LblImportHint"] = "1 click selects both a Scoreboard and its matched Replay Wipe. Supports safe Sider ZIP imports.",
        ["LblTvPreset"] = "Live TV Watermark (Football Club Official)",
        ["LblTvPresetSub"] = "Choose from 10 broadcast styles or upload your own custom PNG logo.",
        ["LblIncludedPack"] = "Included in Broadcast Pack",
        ["LblBuiltInTv"] = "TV Watermark",
        ["LblPairedWipe"] = "Replay Wipe",
        ["BtnSyncMenuAccent"] = "Sync Menu Accent",
        ["LblAdvancedWipe"] = "Advanced: Override Replay Wipe",
        ["BtnResetPackWipe"] = "Reset to Pack Default",
        ["BtnDeletePresetTooltip"] = "Delete imported pack",
        ["TvModeNone"] = "Clean (Off)",
        ["TvModeCustom"] = "Custom Logo (PNG)",
        ["BtnUploadTvLogo"] = "Choose PNG...",
        ["LblTvNote"] = "Ensure Time & Score is enabled in PES 2017 Match Screen Settings.",
        ["LblExternalSbNote"] = "League packs use their authentic built-in broadcast layout and TV watermark.",
        ["BtnApplyMatchday"] = "Apply to Game",
        ["LblCardOvr"] = "Sample OVR",
        ["LblCardPos"] = "Position",
        ["LblCardName"] = "Name",
        ["BtnReplaceCard"] = "Replace Card Frame...",
        ["BtnCompileCard"] = "Apply Player Card",
        ["LblActive"] = "Active",

        // 4. Video & Audio
        ["MediaTitle"] = "Video & Audio",
        ["MediaSub"] = "Preview & replace opening game videos and toggle custom menu navigation audio.",
        ["TabVideoIntro"] = "Main Intro Video",
        ["TabVideoSplash"] = "Opening Splash",
        ["LblIntroVideo"] = "Main Intro Video",
        ["LblSplashVideo"] = "Opening Splash Video",
        ["LblVideoSource"] = "Video Source File",
        ["LblCompiledSize"] = "Compiled Output",
        ["BtnPreviewTrim"] = "Preview Trim",
        ["LblStartSec"] = "Start (sec)",
        ["LblDurSec"] = "Duration (0 = full)",
        ["LblBitrate"] = "Bitrate",
        ["LblMuteAudio"] = "Mute video audio",
        ["BtnChooseVideo"] = "Choose Video...",
        ["BtnEncodeVideo"] = "Compile & Apply Video",
        ["LblMenuAudio"] = "Menu Sound Effects",
        ["LblEnableSfx"] = "Use Football Club / PS5 menu audio",
        ["LblSfxNote"] = "Turn off to restore original PES 2017 menu sounds. Stadium ambience stays intact.",
        ["BtnApplyAudio"] = "Apply Audio Settings",

        // 5. Deploy & Load Order
        ["DepTitle"] = "Deploy & Load Order",
        ["DepSub"] = "Manage package priority alongside patches like T99, then build and deploy.",
        ["LblLoadOrderCard"] = "Game Load Order",
        ["LblLoadOrderRule"] = "Bottom entry has the highest priority.",
        ["BtnAutoFix"] = "Auto-Fix Order",
        ["BtnSaveOrder"] = "Save Order",
        ["LblBuildPanel"] = "Build Settings",
        ["ChkAutoDeploy"] = "Auto-deploy package to game download folder",
        ["ChkPreviewSheet"] = "Generate visual Contact Sheet preview",
        ["ChkRebuildVideos"] = "Re-encode videos during Full Rebuild",
        ["BtnCancel"] = "Cancel",
        ["BtnToggleConsole"] = "Build Console",
        ["BtnCopyLog"] = "Copy",
        ["BtnClearLog"] = "Clear",
        ["DpGuardOk"] = "Healthy — mod package is at the bottom (highest priority).",
        ["DpGuardWarnOrder"] = "Mod package is not at the bottom and may be overridden by another patch.",
        ["DpGuardWarnMissing"] = "Mod package is not enabled in the game load order.",
    };
}
