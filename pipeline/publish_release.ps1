<#
  Publishes a clean, self-contained Windows x64 Portable Release of Football Club Studio.
  End users require ZERO .NET Runtime installation — just extract & run FootballClubStudio.exe!
  Output: dist\FootballClubStudio-v1.1.0-win-x64\

  Usage:
    powershell -ExecutionPolicy Bypass -File .\pipeline\publish_release.ps1 [-SingleFile] [-Zip]
#>
param(
    [string]$Version = "1.1.0",
    [switch]$SingleFile,
    [switch]$Zip
)

$ErrorActionPreference = 'Stop'
$modRoot  = Split-Path -Parent $PSScriptRoot
$appProj  = Join-Path $modRoot 'src\FootballClubStudio.App\FootballClubStudio.App.csproj'
$distRoot = Join-Path $modRoot 'dist'
$outDir   = Join-Path $distRoot "FootballClubStudio-v$Version-win-x64"

Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  Publishing Football Club Studio v$Version (Portable win-x64)" -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan

if (Test-Path $outDir) {
    Remove-Item $outDir -Recurse -Force
}
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

# 1) Publish self-contained .NET 8 WPF app (strip debug symbols for clean release)
$pubArgs = @(
    'publish', $appProj,
    '-c', 'Release',
    '-r', 'win-x64',
    '--self-contained', 'true',
    '-p:DebugType=None',
    '-p:DebugSymbols=false',
    '-p:IncludeNativeLibrariesForSelfExtract=true',
    '-o', $outDir
)
if ($SingleFile) { $pubArgs += '-p:PublishSingleFile=true' }

& dotnet @pubArgs
if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed (exit $LASTEXITCODE)" }

# 2) Bundle clean assets/ (keeping official artwork + bundled Broadcast Packs, excluding stale generated PNGs & personal overrides) & pipeline/
Write-Host "[2/4] Bundling clean assets/ and pipeline/..." -ForegroundColor Cyan
$excludeDirs  = @('custom_photos', 'custom_balls', 'custom_sfx', 'brand_flat', 'ingame_ui', 'matchday_pkgA', 'matchday_pkgB', 'menu_compes')
$excludeFiles = @(
    'preview_ingame*.png', 'preview_wipe.png', 'tile_focus_overrides.json',
    'custom_tv_bug.png', 'intro_video_clean.mp4', 'bg_common_submenu_ref.jpg',
    'cmnTexture_fc.png', 'cmnTexturePes_fc.png', 'cmnPlate_fc.png',
    'ps5_dualsense_cutout.png', 'ps5_sideSelectWin.png', 'ps5_sideMatchMembers.png',
    'ps5_keyConfig.png', 'ps5_game2dReplayPs3.png'
)
robocopy (Join-Path $modRoot 'assets') (Join-Path $outDir 'assets') /E /XD $excludeDirs /XF $excludeFiles /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy assets failed ($LASTEXITCODE)" }

robocopy (Join-Path $modRoot 'pipeline') (Join-Path $outDir 'pipeline') /E /XF publish_release.ps1 /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy pipeline failed ($LASTEXITCODE)" }

# Reset portable theme_config.json to canonical Football Club Green (FC_Green) official default without modifying developer workspace!
$distCfgPath = Join-Path $outDir 'assets\theme_config.json'
if (Test-Path -LiteralPath $distCfgPath) {
    $cfgObj = Get-Content -LiteralPath $distCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $cfgObj.preset = 'FC_Green'
    if ($cfgObj.presets.PSObject.Properties.Name -contains 'FC_Green') {
        foreach ($prop in $cfgObj.presets.FC_Green.PSObject.Properties) {
            $cfgObj.colors.($prop.Name) = $prop.Value
        }
    }
    if ($cfgObj.presets.PSObject.Properties.Name -contains 'FC_Custom') {
        $cfgObj.presets.PSObject.Properties.Remove('FC_Custom')
    }
    $cfgObj.brand.tvBugDefault     = 'PESN'
    $cfgObj.brand.scoreboardPreset = 'fc_stacked'
    $cfgObj.brand.transitionPreset = 'fc_ribbon'
    $cfgObj.brand.sfxProfile       = 'pes2006'
    $cfgObj.brand.hideTitleVersion = $true
    [IO.File]::WriteAllText($distCfgPath, ($cfgObj | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding($false)))
    Write-Host "  Reset portable assets\theme_config.json -> canonical default FC_Green (PESN / fc_stacked / fc_ribbon)." -ForegroundColor Green

    # Re-compose portable assets\tiles_all_42 in canonical FC_Green (without touching developer workspace!)
    $prevPubPreset = $env:PES2017_THEME_PRESET
    $env:PES2017_THEME_PRESET = 'FC_Green'
    try {
        powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $outDir 'pipeline\compose_fc_tiles.ps1') | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Portable FC_Green tile compose failed ($LASTEXITCODE)" }
        Write-Host "  Composed 41 portable thumbnail tiles in canonical FC_Green." -ForegroundColor Green
    } finally {
        if ($null -eq $prevPubPreset) { Remove-Item Env:PES2017_THEME_PRESET -ErrorAction SilentlyContinue }
        else { $env:PES2017_THEME_PRESET = $prevPubPreset }
    }
}

# Create clean empty workspace/ directories (NEVER ship workspace/vanilla_backup/ Konami files!)
New-Item -ItemType Directory -Path (Join-Path $outDir 'workspace\vanilla_backup') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $outDir 'workspace\staging') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $outDir 'workspace\output') -Force | Out-Null

# Bundle LICENSE & README.md for clean public attribution
foreach ($docFile in @('LICENSE', 'README.md')) {
    $srcDoc = Join-Path $modRoot $docFile
    if (Test-Path -LiteralPath $srcDoc) { Copy-Item -LiteralPath $srcDoc -Destination (Join-Path $outDir $docFile) -Force }
}

# 3) Write clean end-user Quick-Start README.txt
Write-Host "[3/4] Writing Quick-Start README.txt..." -ForegroundColor Cyan
$quickReadme = @"
Football Club Studio v$Version (Portable Edition)
© TheHasCraft — Pure-CPK UI Mod Studio for PES 2017
=================================================================

QUICK START (ID):
1. Jalankan FootballClubStudio.exe langsung dari folder ini.
2. Pastikan lokasi folder instalasi PES 2017 terdeteksi di tab Ringkasan (Overview).
3. Pilih tema warna, gambar, paket siaran TV (Broadcast Packs), atau video pembuka.
4. Klik 'Build Mod' (atau 'Rebuild Penuh' untuk pemasangan pertama kali — template vanilla PES 2017 & 3 video .usm akan otomatis disiapkan secara read-only).
5. Pastikan 'FootballClub_UI_Mod.cpk' berada di urutan paling bawah di tab Deploy & Urutan.

QUICK START (EN):
1. Launch FootballClubStudio.exe directly from this folder.
2. Verify your PES 2017 install path on the Overview tab.
3. Customize color palette, artworks, 1-click Broadcast Packs, or opening videos.
4. Click 'Build Mod' (or 'Full Rebuild' on first install — vanilla PES 2017 templates and all 3 opening/wipe .usm videos are initialized automatically, read-only).
5. Verify 'FootballClub_UI_Mod.cpk' is at the bottom slot in Deploy & Load Order.

REQUIREMENTS FOR FULL REBUILD:
- Node.js (v18+)
- FFmpeg (required for custom Menu SFX ADX encoding, opening .usm video encoding, WebP conversion, & replay wipe previews)
- Original PES 2017 Data\ folder (read-only — never modified!)
"@
Set-Content (Join-Path $outDir 'README.txt') $quickReadme -Encoding UTF8

# 4) Optional ZIP archive for public sharing (uses .NET ZipFile to avoid PowerShell wildcard issues)
if ($Zip) {
    $zipOut = Join-Path $distRoot "FootballClubStudio-v$Version-win-x64.zip"
    if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }
    Write-Host "[4/4] Creating public archive -> $zipOut" -ForegroundColor Cyan
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($outDir, $zipOut, [IO.Compression.CompressionLevel]::Optimal, $false)
}

$totalMb = [math]::Round(((Get-ChildItem $outDir -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1)
Write-Host "`n[OK] Portable Release Ready -> $outDir ($totalMb MB)" -ForegroundColor Green
Write-Host "NOTE: workspace\vanilla_backup\ (original Konami files) is intentionally excluded for clean public sharing." -ForegroundColor Yellow
