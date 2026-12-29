<#
  PES 2017 - Football Club UI Mod Visual Preview Contact Sheet Generator
  Decodes ACTUAL compiled .bin & .dds assets straight from workspace\staging\ into one crisp 1920x1200 showcase PNG
  saved to workspace\output\preview_contact_sheet.png (outside workspace\staging so it is never packed into CPK!).
  Usage:
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_preview_sheet.ps1 [-OutPath <path>] [-TvBug <mode>]
#>
param(
    [string]$OutPath = '',
    [string]$TvBug = ''
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"
. "$PSScriptRoot\dds_compiler.ps1"

$modRoot = Split-Path -Parent $PSScriptRoot
$liveDir = Join-Path $modRoot 'workspace\staging'
$theme   = Get-ModThemeConfig -ModRoot $modRoot
if (-not $OutPath) { $OutPath = Join-Path $modRoot 'workspace\output\preview_contact_sheet.png' }
if (-not $TvBug)   { $TvBug   = $theme.brand.tvBugDefault }

$accCol  = [Pes2017TexLib]::HexColor(255, $theme.colors.accentPrimary)
$voltCol = [Pes2017TexLib]::HexColor(255, $theme.colors.accentVolt)

$bmp = New-Object System.Drawing.Bitmap 1920, 1200, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g   = [Pes2017TexLib]::HQ($bmp)

$fHdr  = New-Object System.Drawing.Font('Bahnschrift', 26, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fSub  = New-Object System.Drawing.Font('Bahnschrift', 15, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fSec  = New-Object System.Drawing.Font('Bahnschrift', 17, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fLbl  = New-Object System.Drawing.Font('Consolas', 11, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$brW   = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
$brDim = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(185, 200, 214, 228))
$brAcc = New-Object System.Drawing.SolidBrush($accCol)
$brCard= New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 16, 20, 27))
$pCard = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(70, 210, 226, 242), 1.2)
$pAcc  = New-Object System.Drawing.Pen($accCol, 2.5)

function Draw-Panel([int]$x, [int]$y, [int]$w, [int]$h, [string]$title) {
    $g.FillRectangle($brCard, $x, $y, $w, $h)
    $g.DrawRectangle($pCard, $x, $y, $w, $h)
    $g.FillRectangle($brAcc, $x, $y, $w, 4)
    $g.DrawString($title, $fSec, $brW, $x + 14, $y + 12)
}

function Draw-FitBmp([System.Drawing.Bitmap]$img, [int]$x, [int]$y, [int]$w, [int]$h) {
    $sc = [Math]::Min($w / [double]$img.Width, $h / [double]$img.Height)
    $dw = [int][Math]::Round($img.Width * $sc)
    $dh = [int][Math]::Round($img.Height * $sc)
    $g.DrawImage($img, $x + [int](($w - $dw) / 2), $y + [int](($h - $dh) / 2), $dw, $dh)
}

function Try-DrawBinTex([string]$binPath, [int]$texIdx, [int]$x, [int]$y, [int]$w, [int]$h) {
    if (-not (Test-Path -LiteralPath $binPath)) { return }
    $im = $null
    try {
        $im = [Pes2017TexLib]::DecodeBinTex($binPath, $texIdx)
        Draw-FitBmp $im $x $y $w $h
    } catch {
        $g.DrawString("External/custom preset", $fLbl, $brDim, $x + 8, $y + [int]($h / 2) - 6)
    } finally {
        if ($null -ne $im) { $im.Dispose() }
    }
}

try {
    # Background studio obsidian
    $g.Clear([System.Drawing.Color]::FromArgb(255, 9, 12, 17))
    $g.FillRectangle($brAcc, 0, 0, 1920, 5)

    # Top Header Bar
    $fileCount = (Get-ChildItem -LiteralPath $liveDir -Recurse -File).Count
    $hasSfx = Test-Path (Join-Path $liveDir 'common\sound\menu\acb\SE_System.acb')
    $g.DrawString("PES 2017 - FOOTBALL CLUB FULL COHESIVE UI MOD  |  LIVE COMPILED PREVIEW SHEET", $fHdr, $brW, 24, 18)
    $g.DrawString("Preset: $($theme.preset) ($($theme.colors.accentPrimary))   |   TV Bug: $TvBug   |   Menu SFX: $(if($hasSfx){'Football Club / PS5 ADX'}else{'Vanilla'})   |   Assets: $fileCount files   |   $(Get-Date -Format 'yyyy-MM-dd HH:mm')", $fSub, $brDim, 26, 52)

    # ---- PANEL 1 (Top-Left): Scoreboard & Broadcast Plates (decoded from compiled .bin) ----
    Draw-Panel 20 84 610 535 "1. BROADCAST SCOREBOARD & MATCH CARD (COMPILED .BIN)"
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\licence\game2dPes.bin') 0 34 128 450 205
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\licence\game2dPes.bin') 1 495 160 120 120
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\licence\licenceTexturePes.bin') 1 34 345 582 258

    # ---- PANEL 2 (Top-Mid): 20 Pre-Match / Pause Vector Icons (decoded from compiled .bin) ----
    Draw-Panel 650 84 610 535 "2. PRE-MATCH & PAUSE 20 VECTOR ICONS (COMPILED .BIN)"
    $iconDir = Join-Path $liveDir 'common\menu\general\matchMenuIcon_tex'
    if (Test-Path -LiteralPath $iconDir) {
        $icons = Get-ChildItem -LiteralPath $iconDir -Filter *.bin | Sort-Object Name
        $idx = 0
        foreach ($ic in $icons) {
            $ix = 668 + ($idx % 4) * 146
            $iy = 132 + [int][Math]::Floor($idx / 4) * 94
            $g.DrawRectangle($pCard, $ix, $iy, 134, 84)
            Try-DrawBinTex $ic.FullName 0 ($ix + 8) ($iy + 6) 118 58
            $lbl = ($ic.BaseName -replace 'matchMenuIcon_','')
            if ($lbl.Length -gt 16) { $lbl = $lbl.Substring(0, 16) }
            $g.DrawString($lbl, $fLbl, $brDim, $ix + 6, $iy + 66)
            $idx++
        }
    }

    # ---- PANEL 3 (Top-Right): Generic Competition Logos & Banners (decoded from compiled .bin) ----
    Draw-Panel 1280 84 620 535 "3. GENERIC COMPETITIONS - LOGOS & BANNERS (UCL UNTOUCHED)"
    $logoNames = @('compeLogo_wePesChamp.bin','compeLogo_wePesClub.bin','compeLogo_wePesNational.bin','compeLogo_konami.bin','compeLogo_myClub.bin')
    for ($i = 0; $i -lt $logoNames.Count; $i++) {
        $p = Join-Path $liveDir ('common\menu\parts\compeLogo_tex\' + $logoNames[$i])
        if (Test-Path $p) {
            $im = [Pes2017TexLib]::DecodeBinTex($p, 0)
            Draw-FitBmp $im (1294 + $i * 119) 132 112 112
            $im.Dispose()
        }
    }
    $banNames = @('compeBanner_wePesChamp.bin','compeBanner_wePesClub.bin','compeBanner_wePesNational.bin','compeBanner_konami.bin','compeBanner_icChamp.bin','compeBanner_myClub.bin')
    for ($i = 0; $i -lt $banNames.Count; $i++) {
        $p = Join-Path $liveDir ('common\menu\parts\compeBanner_tex\' + $banNames[$i])
        if (Test-Path $p) {
            $im = [Pes2017TexLib]::DecodeBinTex($p, 0)
            Draw-FitBmp $im 1296 (256 + $i * 58) 588 52
            $im.Dispose()
        }
    }

    # ---- PANEL 4 (Bottom-Left): On-Pitch 3D Match HUD (decoded from compiled .dds) ----
    Draw-Panel 20 638 610 542 "4. ON-PITCH 3D MATCH HUD - 22 DDS (COMPILED .DDS)"
    $hudItems = @(
        @{ f='d2_power_gauge\d2_power_gauge_alp_nomip.dds';       lbl='Power Gauge';    x=38;  y=690; w=275; h=38 },
        @{ f='d2_power_gauge\mask.dds';                            lbl='Power 4-Seg Mask'; x=335; y=690; w=275; h=38 },
        @{ f='d2_fk\d2_fk_alp_nomip.dds';                          lbl='FK Aim Beam';    x=38;  y=758; w=275; h=44 },
        @{ f='d2_manual_pass\d2_manual_pass_alp_nomip.dds';        lbl='Manual Pass';    x=335; y=758; w=275; h=44 },
        @{ f='d2_pk\d2_pk_alp_nomip.dds';                          lbl='PK Reticle';     x=38;  y=835; w=132; h=132 },
        @{ f='d2_target\d2_target_alp_nomip.dds';                  lbl='Target Ring';    x=184; y=835; w=132; h=132 },
        @{ f='d2_pos_guide\d2_guide_pos_alp_nomip.dds';            lbl='Pos Guide';      x=330; y=835; w=132; h=132 },
        @{ f='d2_support_area\d2_support_area.dds';                lbl='Support Area';   x=476; y=835; w=132; h=132 },
        @{ f='d2_offside\d2_offside_alp_nomip.dds';                lbl='Offside Flag';   x=38;  y=1010; w=110; h=110 },
        @{ f='d2_card\d2_card_alp_nomip.dds';                      lbl='Card Badge';     x=176; y=1010; w=110; h=110 },
        @{ f='d2_offside_line\d2_offside_line_002_alp_nomip.dds';  lbl='VAR Line';       x=318; y=1010; w=120; h=110 },
        @{ f='d2_manual_cursor\d2_munual_cursor_alp_nomip.dds';    lbl='Manual Aim';     x=456; y=1042; w=156; h=46 }
    )
    foreach ($hi in $hudItems) {
        $fp = Join-Path $liveDir ('common\render\model\game2d\' + $hi.f)
        if (Test-Path $fp) {
            $im = [Pes2017DdsCompiler]::DecodeDdsToBitmap($fp)
            $g.DrawRectangle($pCard, $hi.x, $hi.y, $hi.w, $hi.h)
            Draw-FitBmp $im ($hi.x + 3) ($hi.y + 3) ($hi.w - 6) ($hi.h - 6)
            $g.DrawString($hi.lbl, $fLbl, $brDim, $hi.x, $hi.y + $hi.h + 3)
            $im.Dispose()
        }
    }

    # ---- PANEL 5 (Bottom-Mid): Menu Tiles & LED Stadium Adboards (decoded from compiled .bin/.dds) ----
    Draw-Panel 650 638 610 542 "5. MAIN MENU TILES & MULTI-SPONSOR LED ADBOARDS"
    $tileSample = @(
        'common\menu\general\topModeSelectDMMTile01_tex\dmmTile_exhibition.bin',
        'common\menu\general\topModeSelectDMMTile03_tex\dmmTile_ML.bin',
        'common\menu\general\topModeSelectDMMTile02_tex\dmmTile_UCL.bin',
        'common\menu\general\topModeSelectDMMTile04_tex\dmmTile_transferUpdate.bin'
    )
    for ($i = 0; $i -lt $tileSample.Count; $i++) {
        $p = Join-Path $liveDir $tileSample[$i]
        if (Test-Path $p) {
            $im = [Pes2017TexLib]::DecodeBinTex($p, 0)
            $tx = 668 + ($i % 2) * 292
            $ty = 684 + [int][Math]::Floor($i / 2) * 124
            Draw-FitBmp $im $tx $ty 282 114
            $im.Dispose()
        }
    }
    $adSample = @(
        'common\bg\model\bg\bill\st014\texture\bill_face_my_01_00.dds',
        'common\bg\model\bg\bill\st014\texture\bill_face_my_02_00.dds',
        'common\bg\model\bg\bill\st014\texture\bill_face_my_04_00.dds',
        'common\bg\model\bg\bill\st014\texture\bill_face_my_07_00.dds',
        'common\bg\model\bg\bill\st014\texture\bill_face_wep_l_00.dds'
    )
    for ($i = 0; $i -lt $adSample.Count; $i++) {
        $p = Join-Path $liveDir $adSample[$i]
        if (Test-Path $p) {
            $im = [Pes2017DdsCompiler]::DecodeDdsToBitmap($p)
            Draw-FitBmp $im 668 (940 + $i * 46) 574 40
            $im.Dispose()
        }
    }

    # ---- PANEL 6 (Bottom-Right): PS5 DualSense Controller, Rank Arrows & Player Cards ----
    Draw-Panel 1280 638 620 542 "6. PS5 DUALSENSE, PLAYER CARDS, RANK ARROWS & CHROME"
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\mode\keyConfig.bin') 0 1296 686 588 182
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\system\cmnPlayer.bin') 0 1296 882 350 185
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\system\cmnIconRankArrow.bin') 0 1660 886 96 96
    Try-DrawBinTex (Join-Path $liveDir 'common\menu\system\cmnTexture.bin') 0 1660 990 220 130

    $g.DrawString("Fonts: 10 Bahnschrift WFNT (pes, matchBold, LPsm, plname, num*, edit_fnt) + ext_fnt PS5", $fLbl, $brAcc, 1296, 1146)

    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutPath) | Out-Null
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    Write-Host "Generated live preview contact sheet -> $OutPath" -ForegroundColor Green
} finally {
    $fHdr.Dispose(); $fSub.Dispose(); $fSec.Dispose(); $fLbl.Dispose()
    $brW.Dispose(); $brDim.Dispose(); $brAcc.Dispose(); $brCard.Dispose()
    $pCard.Dispose(); $pAcc.Dispose(); $g.Dispose(); $bmp.Dispose()
}
