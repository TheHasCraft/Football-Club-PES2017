<#
  PES 2017 - Football Club + PS5 DualSense Full Cohesive UI Mod One-Click Rebuild Pipeline
  Usage:
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_all.ps1 `
      [-ThemePreset FC_Green|FC_Cyan|FC_Gold] `
      [-TvBug PESN|FC|None] `
      [-RebuildVideos] [-CleanIntroVideo] [-SkipMenuSfx] [-Preview] [-NoDeploy]
#>
param(
    [string]$ThemePreset = '',
    [ValidateSet('','PESN','FC','beIN','ESPN','SkySports','TNTSports','Indosiar','DAZN','Custom','None')]
    [string]$TvBug = '',
    [switch]$RebuildVideos,
    [switch]$CleanIntroVideo,
    [switch]$SkipMenuSfx,
    [switch]$Preview,
    [switch]$NoDeploy
)
$ErrorActionPreference = 'Stop'
$modRoot = Split-Path -Parent $PSScriptRoot
$prevPresetEnv = $env:PES2017_THEME_PRESET
if ($ThemePreset) { $env:PES2017_THEME_PRESET = $ThemePreset }

Push-Location $modRoot
try {
    node .\pipeline\ensure_vanilla_backup.js
    if ($LASTEXITCODE -ne 0) { throw "ensure_vanilla_backup.js failed" }

    Write-Host "`n[1/11] Building clean logo-free 1920x1080 studio submenu background (if ref exists)..." -ForegroundColor Cyan
    if (Test-Path '.\assets\bg_common_submenu_ref.jpg') {
        powershell -ExecutionPolicy Bypass -File .\pipeline\build_submenu_bg.ps1
        if ($LASTEXITCODE -ne 0) { throw "build_submenu_bg.ps1 failed" }
    } else {
        Write-Host "  Using existing assets\bg_common_submenu_v2.png." -ForegroundColor DarkGray
    }

    Write-Host "`n[2/11] Building PS5 DualSense Monochrome buttons (ext_fnt.bin) & controller cutouts..." -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_ps5_buttons.ps1
    if ($LASTEXITCODE -ne 0) { throw "build_ps5_buttons.ps1 failed" }

    Write-Host "`n[3/11] Extracting flat FOOTBALL CLUB brand assets & composing Packages A-D, Menu Icons, Generic Compes & Polish..." -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File .\pipeline\fc_brand_logo.ps1
    if ($LASTEXITCODE -ne 0) { throw "fc_brand_logo.ps1 failed" }
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_ingame_ui.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_ingame_ui.ps1 failed" }
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_polish_p1_p4.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_polish_p1_p4.ps1 failed" }
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_menu_compes.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_menu_compes.ps1 failed" }

    $pkgAArgs = @('-ExecutionPolicy', 'Bypass', '-File', '.\pipeline\compose_fc_broadcast_pkgA.ps1')
    if ($TvBug)       { $pkgAArgs += @('-TvBug', $TvBug) }
    if ($ThemePreset) { $pkgAArgs += @('-ThemePreset', $ThemePreset) }
    powershell @pkgAArgs
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_broadcast_pkgA.ps1 failed" }

    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_hud_pkgB.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_hud_pkgB.ps1 failed" }
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_adboards_pkgC.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_adboards_pkgC.ps1 failed" }
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_3d_pkgD.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_3d_pkgD.ps1 failed" }

    Write-Host "`n[4/11] Composing 41 Clean Full-Bleed Football Club menu tiles..." -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_tiles.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_tiles.ps1 failed" }

    Write-Host "`n[5/11] Composing global UI Chrome (cmnTexture [PS5 R3], cmnTexturePes, cmnPlate)..." -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_chrome.ps1
    if ($LASTEXITCODE -ne 0) { throw "compose_fc_chrome.ps1 failed" }

    Write-Host "`n[6/11] Building 10 Football Club geometric UI, numeric & Edit Mode fonts (incl. edit_fnt.bin)..." -ForegroundColor Cyan
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_fc_fonts.ps1
    if ($LASTEXITCODE -ne 0) { throw "build_fc_fonts.ps1 failed" }

    Write-Host "`n[7/11] Compiling all 158 UI texture .bin files (ARGB8888 + DXT1 + DXT5 + multi-tex) + syncing effect XML..." -ForegroundColor Cyan
    # Clean leftover external league scoreboard & transition files before rebuilding official Football Club UI
    $licDir = '.\workspace\staging\common\menu\licence'
    if (Test-Path -LiteralPath $licDir) {
        foreach ($extra in @(
            'game2dUcl.bin','game2dUclCompeWinner.bin','game2dUclEnter.bin','game2dUclLayout.bin','game2dUclPk.bin','licenceTextureUcl.bin','resultTeamRecordUcl.bin',
            'game2dEngF.bin','game2dEngFCompeWinner.bin','game2dEngFEnter.bin','game2dEngFLayout.bin','game2dEngFPk.bin','licenceTextureEngF.bin','resultTeamRecordEngF.bin'
        )) {
            $ep = Join-Path $licDir $extra
            if (Test-Path -LiteralPath $ep) { Remove-Item -LiteralPath $ep -Force }
        }
    }
    $fadeDir = '.\workspace\staging\common\menu\fade'
    if (Test-Path -LiteralPath $fadeDir) {
        foreach ($ew in @('UCLwipe_hd.usm','LG1wipe.usm')) {
            $wp = Join-Path $fadeDir $ew
            if (Test-Path -LiteralPath $wp) { Remove-Item -LiteralPath $wp -Force }
        }
    }
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_mod_bins.ps1
    if ($LASTEXITCODE -ne 0) { throw "build_mod_bins.ps1 failed" }

    Write-Host "`n[8/11] Patching Konami blue AFP FontColor & CXFORM constants across all PES 2017 menus..." -ForegroundColor Cyan
    node .\pipeline\patch_font_colors.js
    if ($LASTEXITCODE -ne 0) { throw "patch_font_colors.js failed" }

    Write-Host "`n[9/11] Patching GE2D vector fills (13 bins), straightening 18 curved broadcast masks, & applying Stacked Football Club Scoreboard..." -ForegroundColor Cyan
    node .\pipeline\patch_dmm_tabs.js
    if ($LASTEXITCODE -ne 0) { throw "patch_dmm_tabs.js failed" }
    node .\pipeline\straighten_broadcast_ge2d.js
    if ($LASTEXITCODE -ne 0) { throw "straighten_broadcast_ge2d.js failed" }
    $sbArgs = @('.\pipeline\patch_fc_stacked_scoreboard.js')
    if ($TvBug) { $sbArgs += @('--tv-bug', $TvBug) }
    node @sbArgs
    if ($LASTEXITCODE -ne 0) { throw "patch_fc_stacked_scoreboard.js failed" }
    node .\pipeline\patch_broadcast_layouts.js
    if ($LASTEXITCODE -ne 0) { throw "patch_broadcast_layouts.js failed" }
    node .\pipeline\patch_fc_player_card.js
    if ($LASTEXITCODE -ne 0) { throw "patch_fc_player_card.js failed" }
    node .\pipeline\patch_fc_strings_and_title.js
    if ($LASTEXITCODE -ne 0) { throw "patch_fc_strings_and_title.js failed" }

    Write-Host "`n[10/11] Building Football Club / PS5 DualSense Menu UI Sound Effects (SE_System.acb)..." -ForegroundColor Cyan
    if ($SkipMenuSfx) {
        $sfxOut = '.\workspace\staging\common\sound\menu\acb\SE_System.acb'
        if (Test-Path $sfxOut) { Remove-Item -Force $sfxOut }
        Write-Host "  Skipped custom Menu SFX (-SkipMenuSfx; vanilla PES 2017 menu audio active)." -ForegroundColor Yellow
    } else {
        node .\pipeline\build_menu_sfx_acb.js
        if ($LASTEXITCODE -ne 0) { throw "build_menu_sfx_acb.js failed" }
    }

    $pvOut   = '.\workspace\staging\movie\pv.usm'
    $ciOut   = '.\workspace\staging\movie\WEPES_CI.usm'
    $wipeOut = '.\workspace\staging\common\menu\fade\WEPESwipe_hd.usm'
    $fcWipePreset = '.\assets\presets\transitions\fc_ribbon\WEPESwipe_hd.usm'

    if ($RebuildVideos -or -not (Test-Path -LiteralPath $pvOut) -or -not (Test-Path -LiteralPath $ciOut) -or -not (Test-Path -LiteralPath $wipeOut)) {
        Write-Host "`n[10b] Ensuring opening ESRB Rating E, intro pv.usm, & WEPESwipe_hd.usm..." -ForegroundColor Cyan
        if ($RebuildVideos -or -not (Test-Path -LiteralPath $ciOut)) {
            if ($RebuildVideos -or -not (Test-Path -LiteralPath '.\assets\esrb_rating_e_intro.mp4')) {
                powershell -ExecutionPolicy Bypass -File .\pipeline\build_esrb_rating_splash.ps1
                if ($LASTEXITCODE -ne 0) { throw "build_esrb_rating_splash.ps1 failed" }
            }
            node .\pipeline\build_intro_usm.js --input .\assets\esrb_rating_e_intro.mp4 --target wepes_ci
            if ($LASTEXITCODE -ne 0) { throw "build_intro_usm.js (wepes_ci) failed" }
        }
        if ($RebuildVideos -or -not (Test-Path -LiteralPath $pvOut)) {
            $pvInput = '.\assets\intro_video.mp4'
            if ($CleanIntroVideo) {
                powershell -ExecutionPolicy Bypass -File .\pipeline\fix_intro_video.ps1
                if ($LASTEXITCODE -ne 0) { throw "fix_intro_video.ps1 failed" }
                $pvInput = '.\assets\intro_video_clean.mp4'
            }
            if (Test-Path -LiteralPath $pvInput) {
                node .\pipeline\build_intro_usm.js --input $pvInput --target pv
                if ($LASTEXITCODE -ne 0) { throw "build_intro_usm.js (pv) failed" }
            }
        }
        if ($RebuildVideos) {
            node .\pipeline\build_wipe_usm.js
            if ($LASTEXITCODE -ne 0) { throw "build_wipe_usm.js failed" }
        } elseif (-not (Test-Path -LiteralPath $wipeOut)) {
            if (Test-Path -LiteralPath $fcWipePreset) {
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $wipeOut) | Out-Null
                Copy-Item -LiteralPath $fcWipePreset -Destination $wipeOut -Force
                Write-Host "  Restored bundled Football Club 60fps wipe -> common\menu\fade\WEPESwipe_hd.usm" -ForegroundColor Green
            } else {
                node .\pipeline\build_wipe_usm.js
                if ($LASTEXITCODE -ne 0) { throw "build_wipe_usm.js failed" }
            }
        }
    }

    Write-Host "`n[11/11] Packing & SHA-256 verifying FootballClub_UI_Mod.cpk..." -ForegroundColor Cyan
    $packArgs = @('.\pipeline\pack_cpk.js')
    if ($NoDeploy) { $packArgs += '--no-deploy' }
    node @packArgs
    if ($LASTEXITCODE -ne 0) { throw "pack_cpk.js failed" }

    if ($Preview) {
        Write-Host "`n[Preview] Rendering live-decoded visual contact sheet..." -ForegroundColor Cyan
        $prevArgs = @('-ExecutionPolicy', 'Bypass', '-File', '.\pipeline\build_preview_sheet.ps1')
        if ($TvBug) { $prevArgs += @('-TvBug', $TvBug) }
        powershell @prevArgs
        if ($LASTEXITCODE -ne 0) { throw "build_preview_sheet.ps1 failed" }
    }

    Write-Host "`nALL DONE! PES 2017 Football Club + PS5 DualSense Full Cohesive UI Mod rebuilt & verified 100%." -ForegroundColor Green
} finally {
    if ($null -eq $prevPresetEnv) { Remove-Item Env:PES2017_THEME_PRESET -ErrorAction SilentlyContinue }
    else { $env:PES2017_THEME_PRESET = $prevPresetEnv }
    Pop-Location
}
