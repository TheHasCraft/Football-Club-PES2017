<#
  PES 2017 - Football Club Clean Full-Bleed Cinematic Menu Tile Auto-Composer
  Generates all 41 Main Menu & Sub-Menu PNG tiles in assets\tiles_all_42
  with modern Clean Full-Bleed Football Club styling:
    - 100% Full-Bleed Cinematic photography/renders (zero empty black half-cards!)
    - Smart Cover-Crop with per-tile focal points (big heroic subjects on 594x147, 594x264 & 852x240, ZERO cropped heads/trophies)
    - Clean minimal aesthetic (no cluttered dot-matrix, center triangle watermark, or heavy diagonal slash over subjects)
    - Smooth translucent left gradient scrim so PES 2017 medallion icons & white titles remain >10:1 readable
    - Crisp 3px Football Club category accent edge rail & razor-thin glass border
    - Supports custom photo overrides (.png, .jpg, .jpeg, .bmp, AND auto-converts .webp via FFmpeg!)

  Custom photo override:
    Drop any .png / .jpg / .webp into assets\custom_photos\ named either:
      - Exact tile name, e.g. dmmTile_exhibition.jpg, dmmTile_ML.png
      - Category alias,  e.g. exhibition.jpg, quick.jpg, friendlyMatch.jpg, online.jpg, onSetting.jpg,
                              teamLobby.jpg, ML.png, BL.jpg, UCL.png, UEL.png, ACL.png,
                              cup.jpg, league.jpg, myClub.jpg, training.jpg, edit.jpg, option.jpg, exit.jpg
    Then re-run this script, followed by build_mod_bins.ps1 and pack_cpk.js.
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcCleanTileComposer').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class FcCleanTileComposer {
    static Color HexColor(int alpha, string hex) {
        hex = hex.TrimStart('#');
        int r = Convert.ToInt32(hex.Substring(0, 2), 16);
        int g = Convert.ToInt32(hex.Substring(2, 2), 16);
        int b = Convert.ToInt32(hex.Substring(4, 2), 16);
        return Color.FromArgb(alpha, r, g, b);
    }

    public static void ComposeTile(
        string srcPath,
        string outPath,
        int W,
        int H,
        string accentHex,
        string secondaryHex,
        bool isLegacyTile,
        float focusX,
        float focusY,
        float contrastBoost,
        float brightOffset,
        bool addExitNeonAccent
    ) {
        Color accent = HexColor(255, accentHex);
        Color sec    = HexColor(255, secondaryHex);
        Color silver = HexColor(255, "DCE6F2");

        using (Bitmap raw = new Bitmap(srcPath))
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            // Trim legacy 6px left rail & 2px hairline borders from older 594x264/594x147 raw tiles; keep 100% of hi-res 16:9 masters
            int cropX = isLegacyTile ? Math.Max(8, (int)(raw.Width * 0.025f)) : 0;
            int cropY = isLegacyTile ? 2 : 0;
            int cropW = Math.Max(32, raw.Width - cropX - (isLegacyTile ? 3 : 0));
            int cropH = Math.Max(32, raw.Height - cropY - (isLegacyTile ? 3 : 0));

            // 1. Clean Obsidian Studio Base (in case wide 852x240 banner uses a 594x264 legacy source)
            using (LinearGradientBrush bg = new LinearGradientBrush(
                new Point(0, 0), new Point(W, H),
                Color.FromArgb(255, 8, 11, 16), Color.FromArgb(255, 13, 18, 26))) {
                g.FillRectangle(bg, 0, 0, W, H);
            }

            // 2. Smart Full-Bleed Cover-Crop!
            // For hi-res 16:9 masters & standard tiles (594x264, 594x147), cover 100% of (W x H) so subjects are BIG, HEROIC, and FULL-BLEED!
            // Exception: for wide 852x240 banners sourced from legacy 594x264, scale by height-cover (1.0x..1.18x) flush-right + smooth feather
            // so heads/trophies aren't overly zoomed vertically while still filling ~80%+ of the banner cleanly.
            float scaleCover = Math.Max((float)W / cropW, (float)H / cropH);
            bool gentleWideBanner = (W > 750 && isLegacyTile && ((float)cropW / cropH) < 2.5f);

            using (ImageAttributes ia = new ImageAttributes()) {
                float c = contrastBoost;
                float t = 0.5f * (1.0f - c) + brightOffset;
                ColorMatrix cm = new ColorMatrix(new float[][] {
                    new float[] { c, 0, 0, 0, 0 },
                    new float[] { 0, c, 0, 0, 0 },
                    new float[] { 0, 0, c, 0, 0 },
                    new float[] { 0, 0, 0, 1, 0 },
                    new float[] { t, t, t, 0, 1 }
                });
                ia.SetColorMatrix(cm);

                if (!gentleWideBanner) {
                    int takeW = Math.Min(cropW, Math.Max(16, (int)Math.Round(W / scaleCover)));
                    int takeH = Math.Min(cropH, Math.Max(16, (int)Math.Round(H / scaleCover)));
                    int sx = cropX + Math.Max(0, Math.Min(cropW - takeW, (int)Math.Round((cropW - takeW) * focusX)));
                    int sy = cropY + Math.Max(0, Math.Min(cropH - takeH, (int)Math.Round((cropH - takeH) * focusY)));
                    g.DrawImage(raw, new Rectangle(0, 0, W, H), sx, sy, takeW, takeH, GraphicsUnit.Pixel, ia);
                } else {
                    // Wide 852x240 sub-menu banner from legacy 594x264: zoom 1.15x vertically (keeps full head/trophy intact) -> ~640px wide flush-right!
                    float sc = ((float)H / cropH) * 1.16f;
                    int drawW = Math.Min(W, (int)Math.Round(cropW * sc));
                    int takeH = Math.Min(cropH, (int)Math.Round(H / sc));
                    int sy = cropY + Math.Max(0, Math.Min(cropH - takeH, (int)Math.Round((cropH - takeH) * focusY)));
                    int drawX = W - drawW;

                    using (Bitmap sub = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
                        using (Graphics sg = Graphics.FromImage(sub)) {
                            sg.Clear(Color.Transparent);
                            sg.InterpolationMode = InterpolationMode.HighQualityBicubic;
                            sg.PixelOffsetMode = PixelOffsetMode.HighQuality;
                            sg.DrawImage(raw, new Rectangle(drawX, 0, drawW, H), cropX, sy, cropW, takeH, GraphicsUnit.Pixel, ia);
                        }
                        // Seamless feather across left edge of sub layer
                        BitmapData sbd = sub.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                        byte[] spx = new byte[W * H * 4];
                        Marshal.Copy(sbd.Scan0, spx, 0, spx.Length);
                        float fStart = Math.Max(0f, drawX + 2f);
                        float fEnd   = Math.Min(W * 0.65f, fStart + 150f);
                        for (int y = 0; y < H; y++) {
                            int rOff = y * W * 4;
                            for (int x = 0; x < W; x++) {
                                if (x >= fEnd) break;
                                int idx = rOff + x * 4;
                                float m = (x <= fStart) ? 0f : (x - fStart) / (fEnd - fStart);
                                m = m * m * (3f - 2f * m);
                                spx[idx + 3] = (byte)Math.Round(spx[idx + 3] * m);
                            }
                        }
                        Marshal.Copy(spx, 0, sbd.Scan0, spx.Length);
                        sub.UnlockBits(sbd);
                        g.DrawImage(sub, 0, 0, W, H);
                    }
                }
            }

            // Optional crisp cyan architectural neon accent on right wall for EXIT tunnel (echoing Ref 4 EXIT)
            if (addExitNeonAccent) {
                using (Pen pGlow = new Pen(Color.FromArgb(70, 32, 215, 255), 8.0f))
                using (Pen pCore = new Pen(Color.FromArgb(215, 130, 240, 255), 2.2f)) {
                    PointF[] neon = new PointF[] {
                        new PointF(W - 42f, 0f),
                        new PointF(W - 18f, H * 0.48f),
                        new PointF(W - 44f, H)
                    };
                    g.DrawLines(pGlow, neon);
                    g.DrawLines(pCore, neon);
                }
            }

            // 3. Clean Translucent Left Gradient Scrim (keeps full-bleed photo visible while guaranteeing crisp PES 2017 white text & medallion icon contrast!)
            int scrimW = (int)Math.Round(W * (W > 750 ? 0.46f : 0.48f));
            using (LinearGradientBrush scrim = new LinearGradientBrush(
                new Point(0, 0), new Point(scrimW, 0),
                Color.FromArgb(195, 7, 10, 15), Color.FromArgb(0, 7, 10, 15))) {
                ColorBlend cb = new ColorBlend(3);
                cb.Positions = new float[] { 0f, 0.52f, 1f };
                cb.Colors = new Color[] {
                    Color.FromArgb(195, 7, 10, 15),
                    Color.FromArgb(115, 7, 10, 15),
                    Color.FromArgb(0,   7, 10, 15)
                };
                scrim.InterpolationColors = cb;
                g.FillRectangle(scrim, 0, 0, scrimW, H);
            }

            // Subtle bottom cinematic vignette (light & clean)
            int botH = Math.Max(22, H / 4);
            using (LinearGradientBrush botVig = new LinearGradientBrush(
                new Point(0, H - botH), new Point(0, H),
                Color.FromArgb(0, 5, 8, 12), Color.FromArgb(95, 5, 8, 12))) {
                g.FillRectangle(botVig, 0, H - botH, W, botH);
            }

            // 4. Minimalist Football Club Category Accent Rail (sleek 3px left vertical bar) + subtle 1px silver-glass border
            int railW = W > 750 ? 4 : 3;
            using (LinearGradientBrush rail = new LinearGradientBrush(new Point(0, 0), new Point(0, H), accent, sec)) {
                g.FillRectangle(rail, 0, 0, railW, H);
            }
            using (Pen framePen = new Pen(Color.FromArgb(38, silver.R, silver.G, silver.B), 1.0f)) {
                g.DrawRectangle(framePen, 0, 0, W - 1, H - 1);
            }

            // Guarantee 100% opaque alpha (A=255) for PES 2017 ARGB8888 TXDT tiles
            BitmapData fbd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] fpx = new byte[W * H * 4];
            Marshal.Copy(fbd.Scan0, fpx, 0, fpx.Length);
            for (int i = 3; i < fpx.Length; i += 4) fpx[i] = 255;
            Marshal.Copy(fpx, 0, fbd.Scan0, fpx.Length);
            bmp.UnlockBits(fbd);

            Directory.CreateDirectory(Path.GetDirectoryName(outPath));
            bmp.Save(outPath, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme   = Get-ModThemeConfig -ModRoot $modRoot
$tVolt   = $theme.colors.accentVolt.Trim().TrimStart('#')
$tMid    = $theme.colors.accentEmerald.Trim().TrimStart('#')
$desDir  = Join-Path $modRoot 'assets'
$rawDir  = Join-Path $desDir  'tiles_source_raw'
$custDir = Join-Path $desDir  'custom_photos'
$outDir  = Join-Path $desDir  'tiles_all_42'

if (-not (Test-Path -LiteralPath $rawDir)) {
    throw "Folder sumber mentah tidak ditemukan: $rawDir"
}

# Temp folder for auto-converting .webp custom photos via FFmpeg (fixes GDI+ WebP crash!)
$tmpWebpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("pes2017_webp_" + [System.Guid]::NewGuid().ToString('N').Substring(0,8))
function Convert-WebpIfNeeded($imgPath) {
    if ([System.IO.Path]::GetExtension($imgPath).ToLowerInvariant() -ne '.webp') { return $imgPath }
    $ffm = Get-Command ffmpeg -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
    if (-not $ffm) {
        $wg = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffmpeg.exe'
        if (Test-Path -LiteralPath $wg) { $ffm = $wg }
    }
    if (-not $ffm) { throw "Custom photo .webp ditemukan ($imgPath), tetapi FFmpeg tidak tersedia untuk konversi ke PNG." }
    New-Item -ItemType Directory -Force -Path $tmpWebpDir | Out-Null
    $outPng = Join-Path $tmpWebpDir ([System.IO.Path]::GetFileNameWithoutExtension($imgPath) + '.png')
    & $ffm -y -v error -i $imgPath $outPng
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outPng)) { throw "Gagal mengonversi WebP: $imgPath" }
    return $outPng
}

function Resolve-SourceImage($tileBase, $alias, $fallbackRawBase) {
    foreach ($candidate in @($tileBase, $alias)) {
        if (-not $candidate) { continue }
        foreach ($ext in @('.png', '.jpg', '.jpeg', '.bmp', '.webp')) {
            $p = Join-Path $custDir ($candidate + $ext)
            if (Test-Path -LiteralPath $p) {
                return @{ Path = (Convert-WebpIfNeeded $p); IsCustom = $true }
            }
        }
    }
    $rawPath = Join-Path $rawDir ($fallbackRawBase + '.png')
    if (-not (Test-Path -LiteralPath $rawPath)) { $rawPath = Join-Path $rawDir ($tileBase + '.png') }
    return @{ Path = $rawPath; IsCustom = $false }
}

# All 41 tile specs: exact PES 2017 dimensions, unique master raw, focal point (FX, FY), editorial grading (C, B), & Football Club accent palette
$tileSpecs = @{
    # --- TAB 00 (Home / Large Shortcuts, 594x264) ---
    'dmmTile_cup_large'           = @{ W=594; H=264; Alias='cup';           Raw='dmmTile_cup_large';           Acc='DCE6F2'; Sec='7E8DA0'; FX=0.65; FY=0.35; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_friendlyMatch_large' = @{ W=594; H=264; Alias='friendlyMatch'; Raw='dmmTile_friendlyMatch_large'; Acc=$tVolt; Sec=$tMid; FX=0.58; FY=0.22; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_league_large'        = @{ W=594; H=264; Alias='league';        Raw='dmmTile_league_large';        Acc='E5C158'; Sec='8A6E28'; FX=0.55; FY=0.30; C=1.08; B=0.01;  Exit=$false }
    'dmmTile_notification'        = @{ W=594; H=264; Alias='notification';  Raw='dmmTile_notification';        Acc='18E6C8'; Sec='2E7D8C'; FX=0.58; FY=0.45; C=1.10; B=0.03;  Exit=$false }
    'dmmTile_onCompe_large'       = @{ W=594; H=264; Alias='online';        Raw='dmmTile_onCompe_large';       Acc='18E6C8'; Sec='1B7C96'; FX=0.60; FY=0.45; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_teamLobby_large'     = @{ W=594; H=264; Alias='teamLobby';     Raw='dmmTile_teamLobby_large';     Acc='4DA3FF'; Sec='25599C'; FX=0.62; FY=0.28; C=1.06; B=0.02;  Exit=$false }

    # --- TAB 01 (Match / Kick Off) ---
    'dmmTile_exhibition'          = @{ W=594; H=264; Alias='exhibition';    Raw='dmmTile_exhibition';          Acc=$tVolt; Sec=$tMid; FX=0.62; FY=0.28; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_friendlyMatch'       = @{ W=594; H=147; Alias='friendlyMatch'; Raw='dmmTile_friendlyMatch_large'; Acc=$tVolt; Sec=$tMid; FX=0.60; FY=0.18; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_onDivisions'         = @{ W=594; H=264; Alias='onDivisions';   Raw='dmmTile_onDivisions';         Acc='18E6C8'; Sec='1B7C96'; FX=0.55; FY=0.18; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_quick'               = @{ W=594; H=264; Alias='quick';         Raw='dmmTile_quick';               Acc=$tVolt; Sec=$tMid; FX=0.62; FY=0.20; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_teamLobby'           = @{ W=594; H=147; Alias='teamLobby';     Raw='dmmTile_teamLobby_large';     Acc='4DA3FF'; Sec='25599C'; FX=0.65; FY=0.26; C=1.06; B=0.02;  Exit=$false }

    # --- TAB 02 (Competitions) ---
    'dmmTile_ACL'                 = @{ W=594; H=264; Alias='ACL';           Raw='dmmTile_ACL';                 Acc='B25CFF'; Sec='5E289E'; FX=0.55; FY=0.45; C=1.08; B=0.01;  Exit=$false }
    'dmmTile_cup'                 = @{ W=594; H=147; Alias='cup';           Raw='dmmTile_cup_large';           Acc='DCE6F2'; Sec='7E8DA0'; FX=0.65; FY=0.26; C=1.09; B=0.02;  Exit=$false }
    'dmmTile_league'              = @{ W=594; H=147; Alias='league';        Raw='dmmTile_league_large';        Acc='E5C158'; Sec='8A6E28'; FX=0.55; FY=0.22; C=1.09; B=0.02;  Exit=$false }
    'dmmTile_onCompe'             = @{ W=594; H=147; Alias='online';        Raw='dmmTile_onCompe_large';       Acc='18E6C8'; Sec='1B7C96'; FX=0.60; FY=0.48; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_UCL'                 = @{ W=594; H=264; Alias='UCL';           Raw='dmmTile_UCL';                 Acc='2B82FF'; Sec='16429E'; FX=0.55; FY=0.35; C=1.08; B=0.01;  Exit=$false }
    'dmmTile_UEL'                 = @{ W=594; H=264; Alias='UEL';           Raw='dmmTile_UEL';                 Acc='FF6E1A'; Sec='9E380B'; FX=0.55; FY=0.35; C=1.08; B=0.01;  Exit=$false }

    # --- TAB 03 (Football Life / Career & myClub) ---
    'dmmTile_BL'                  = @{ W=594; H=264; Alias='BL';            Raw='dmmTile_BL';                  Acc='19F29B'; Sec='177C68'; FX=0.55; FY=0.25; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_ML'                  = @{ W=594; H=264; Alias='ML';            Raw='dmmTile_ML';                  Acc=$tVolt; Sec=$tMid; FX=0.60; FY=0.22; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_myClub'              = @{ W=594; H=264; Alias='myClub';        Raw='dmmTile_myClub';              Acc='D6F752'; Sec='6C8F26'; FX=0.62; FY=0.20; C=1.09; B=0.03;  Exit=$false }

    # --- TAB 04 (Extras / System / Edit / Training) ---
    'dmmTile_dataPack'            = @{ W=594; H=147; Alias='dataPack';      Raw='dmmTile_dataPack';            Acc='B8C6D8'; Sec='5D6B7D'; FX=0.55; FY=0.50; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_edit'                = @{ W=594; H=147; Alias='edit';          Raw='dmmTile_edit_large';          Acc=$tVolt; Sec='566678'; FX=0.62; FY=0.38; C=1.12; B=0.04;  Exit=$false }
    'dmmTile_edit_large'          = @{ W=594; H=264; Alias='edit';          Raw='dmmTile_edit_large';          Acc=$tVolt; Sec='566678'; FX=0.60; FY=0.40; C=1.12; B=0.04;  Exit=$false }
    'dmmTile_exit'                = @{ W=594; H=147; Alias='exit';          Raw='dmmTile_exit';                Acc='E84855'; Sec='73242C'; FX=0.58; FY=0.45; C=1.12; B=0.04;  Exit=$true  }
    'dmmTile_highlight'           = @{ W=594; H=147; Alias='highlight';     Raw='dmmTile_highlight';           Acc='C5D2E0'; Sec='637082'; FX=0.62; FY=0.36; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_onSetting'           = @{ W=594; H=147; Alias='onSetting';     Raw='dmmTile_onSetting';           Acc='18E6C8'; Sec='326A78'; FX=0.60; FY=0.46; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_option'              = @{ W=594; H=147; Alias='option';        Raw='dmmTile_option';              Acc='B8C6D8'; Sec='5D6B7D'; FX=0.66; FY=0.36; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_statistic'           = @{ W=594; H=147; Alias='statistic';     Raw='dmmTile_statistic';           Acc='18E6C8'; Sec='466875'; FX=0.62; FY=0.45; C=1.14; B=0.05;  Exit=$false }
    'dmmTile_systemSetting'       = @{ W=594; H=147; Alias='system';        Raw='dmmTile_systemSetting';       Acc='B8C6D8'; Sec='5D6B7D'; FX=0.58; FY=0.46; C=1.06; B=0.01;  Exit=$false }
    'dmmTile_training'            = @{ W=594; H=147; Alias='training';      Raw='dmmTile_training_large';      Acc=$tVolt; Sec=$tMid; FX=0.62; FY=0.52; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_training_large'      = @{ W=594; H=264; Alias='training';      Raw='dmmTile_training_large';      Acc=$tVolt; Sec=$tMid; FX=0.60; FY=0.50; C=1.08; B=0.02;  Exit=$false }
    'dmmTile_transferUpdate'      = @{ W=594; H=147; Alias='transfer';      Raw='dmmTile_transferUpdate';      Acc=$tVolt; Sec=$tMid; FX=0.72; FY=0.50; C=1.08; B=0.02;  Exit=$false }

    # --- SUB-MENU WIDE BANNERS (852x240) ---
    'dmmTileSub_ACL'              = @{ W=852; H=240; Alias='ACL';           Raw='dmmTile_ACL';                 Acc='B25CFF'; Sec='5E289E'; FX=0.55; FY=0.45; C=1.08; B=0.01;  Exit=$false }
    'dmmTileSub_BL'               = @{ W=852; H=240; Alias='BL';            Raw='dmmTile_BL';                  Acc='19F29B'; Sec='177C68'; FX=0.55; FY=0.22; C=1.08; B=0.02;  Exit=$false }
    'dmmTileSub_cup'              = @{ W=852; H=240; Alias='cup';           Raw='dmmTile_cup_large';           Acc='DCE6F2'; Sec='7E8DA0'; FX=0.65; FY=0.30; C=1.08; B=0.02;  Exit=$false }
    'dmmTileSub_exhibition'       = @{ W=852; H=240; Alias='exhibition';    Raw='dmmTile_exhibition';          Acc=$tVolt; Sec=$tMid; FX=0.62; FY=0.24; C=1.08; B=0.02;  Exit=$false }
    'dmmTileSub_league'           = @{ W=852; H=240; Alias='league';        Raw='dmmTile_league_large';        Acc='E5C158'; Sec='8A6E28'; FX=0.55; FY=0.26; C=1.08; B=0.01;  Exit=$false }
    'dmmTileSub_ML'               = @{ W=852; H=240; Alias='ML';            Raw='dmmTile_ML';                  Acc=$tVolt; Sec=$tMid; FX=0.60; FY=0.18; C=1.08; B=0.02;  Exit=$false }
    'dmmTileSub_training'         = @{ W=852; H=240; Alias='training';      Raw='dmmTile_training_large';      Acc=$tVolt; Sec=$tMid; FX=0.60; FY=0.50; C=1.08; B=0.02;  Exit=$false }
    'dmmTileSub_UCL'              = @{ W=852; H=240; Alias='UCL';           Raw='dmmTile_UCL';                 Acc='2B82FF'; Sec='16429E'; FX=0.55; FY=0.35; C=1.08; B=0.01;  Exit=$false }
    'dmmTileSub_UEL'              = @{ W=852; H=240; Alias='UEL';           Raw='dmmTile_UEL';                 Acc='FF6E1A'; Sec='9E380B'; FX=0.55; FY=0.35; C=1.08; B=0.01;  Exit=$false }
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$done = 0
$customUsed = 0

# Load optional Studio focal-point overrides (assets\tile_focus_overrides.json)
$focusOverrides = @{}
$focusJsonPath = Join-Path $desDir 'tile_focus_overrides.json'
if (Test-Path -LiteralPath $focusJsonPath) {
    try {
        $fObj = Get-Content -LiteralPath $focusJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($prop in $fObj.PSObject.Properties) {
            $focusOverrides[$prop.Name] = $prop.Value
        }
    } catch { }
}

try {
    foreach ($kv in ($tileSpecs.GetEnumerator() | Sort-Object Key)) {
        $name = $kv.Key
        $s = $kv.Value
        $src = Resolve-SourceImage $name $s.Alias $s.Raw
        if ($src.IsCustom) { $customUsed++ }
        $useFx = [float]$s.FX
        $useFy = [float]$s.FY
        if ($focusOverrides.ContainsKey($name)) {
            if ($null -ne $focusOverrides[$name].FocusX) { $useFx = [float]$focusOverrides[$name].FocusX }
            if ($null -ne $focusOverrides[$name].FocusY) { $useFy = [float]$focusOverrides[$name].FocusY }
        }
        # Legacy raw tiles (594x264 or 594x147) have a 6px left rail to trim; new hi-res 16:9 masters (W >= 800) & custom photos do NOT!
        $isLegacy = $false
        if (-not $src.IsCustom) {
            $tmpImg = [System.Drawing.Image]::FromFile($src.Path)
            $isLegacy = ($tmpImg.Width -le 600)
            $tmpImg.Dispose()
        }
        $outPng = Join-Path $outDir ($name + '.png')
        [FcCleanTileComposer]::ComposeTile(
            $src.Path, $outPng, $s.W, $s.H, $s.Acc, $s.Sec,
            $isLegacy, $useFx, $useFy, [float]$s.C, [float]$s.B, [bool]$s.Exit
        )
        $done++
    }
} finally {
    if (Test-Path -LiteralPath $tmpWebpDir) { Remove-Item -LiteralPath $tmpWebpDir -Recurse -Force }
}

$sw.Stop()
Write-Output ("Composed $done/41 Clean Full-Bleed Football Club tiles into $outDir in $([Math]::Round($sw.Elapsed.TotalSeconds, 2))s (custom overrides: $customUsed)!")
