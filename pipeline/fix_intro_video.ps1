<#
  PES 2017 - Football Club Intro Video Cleaner (intro_video.mp4 -> intro_video_clean.mp4)
  Removes third-party watermark & fixes text typo while preserving 100% original 3D animations, camera zoom & audio:
    1. t = 5.66..9.18s : Replaces "THEHASCRAFT STUDIO" inside the 3D white medallion (r=230px) with an embossed
                         FOOTBALL CLUB emblem matching exact studio lighting, while letting ONLY vivid neon-green
                         3D crystal laser shards (G - 0.5*(R+B) > 58) slash cleanly OVER it!
    2. t = 9.00..9.74s : Masks dispersing gray "THEHASCRAFT" shatter fragments inside the dark core while
                         preserving 100% of the exploding outer ring shards & vivid green particle blast!
    3. n = 336..460    : Per-frame dynamic VFX cleanup of "PRESTIGIOUS LLEAGUES" -> "PRESTIGIOUS LEAGUES":
       (14.00..19.16s)   tracks the exact camera zoom, diagonal wipe position, and fade-out brightness on EVERY
                         individual frame so there is ZERO double-vision, ZERO zoom drift, and ZERO font mismatch!
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$modRoot = Split-Path -Parent $PSScriptRoot
$desDir  = Join-Path $modRoot 'assets'
$inMp4   = Join-Path $desDir  'intro_video.mp4'
$outMp4  = Join-Path $desDir  'intro_video_clean.mp4'
$logoPng = Join-Path $desDir  'logo_football_club_transparent.png'

if (-not (Test-Path -LiteralPath $inMp4))   { throw "Input video tidak ditemukan: $inMp4" }
if (-not (Test-Path -LiteralPath $logoPng)) { throw "Logo tidak ditemukan: $logoPng" }

$ffm = Get-Command ffmpeg -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $ffm) {
    $wg = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffmpeg.exe'
    if (Test-Path -LiteralPath $wg) { $ffm = $wg }
}
if (-not $ffm) { throw "FFmpeg tidak ditemukan di PATH." }

if (-not ([System.Management.Automation.PSTypeName]'IntroVfxCleaner').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class IntroVfxCleaner {
    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    // 1. Platinum-white 3D embossed inner disc (r=220..230 covers full inner circle incl. outer 'T' bars) + FOOTBALL CLUB emblem
    public static void BuildMedallionOverlay(string logoPath, string outPath) {
        const int W = 1280, H = 720;
        const float cx = 640f, cy = 360f, rInner = 227f, rOuter = 236f;

        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];

            for (int y = 0; y < H; y++) {
                float dy = y - cy;
                for (int x = 0; x < W; x++) {
                    float dx = x - cx;
                    float dist = (float)Math.Sqrt(dx * dx + dy * dy);
                    if (dist > rOuter) continue;

                    float a = 1f;
                    if (dist > rInner) {
                        float t = (dist - rInner) / (rOuter - rInner);
                        a = 1f - t * t * (3f - 2f * t);
                    }
                    float nx = dx / rOuter, ny = dy / rOuter;
                    float baseL = 222f - nx * 9f - ny * 11f;
                    float rimT = Math.Max(0f, (dist - 165f) / 65f);
                    float topLeftBias = Math.Max(0f, (-nx * 0.55f - ny * 0.83f));
                    baseL -= rimT * rimT * (14f + 24f * topLeftBias);

                    int idx = (y * W + x) * 4;
                    px[idx]     = Clamp(baseL + 2f);
                    px[idx + 1] = Clamp(baseL);
                    px[idx + 2] = Clamp(baseL - 2f);
                    px[idx + 3] = Clamp(a * 255f);
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);

            using (Bitmap rawLogo = new Bitmap(logoPath)) {
                int lw = 344;
                int lh = (int)Math.Round(rawLogo.Height * ((float)lw / rawLogo.Width));
                int lx = (int)(cx - lw / 2f);
                int ly = (int)(cy - lh / 2f) - 2;

                using (Bitmap darkLogo = new Bitmap(lw, lh, PixelFormat.Format32bppArgb))
                using (Bitmap shadLogo = new Bitmap(lw, lh, PixelFormat.Format32bppArgb)) {
                    using (Graphics g = Graphics.FromImage(darkLogo)) {
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        g.DrawImage(rawLogo, 0, 0, lw, lh);
                    }
                    BitmapData lbd = darkLogo.LockBits(new Rectangle(0, 0, lw, lh), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                    BitmapData sbd = shadLogo.LockBits(new Rectangle(0, 0, lw, lh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    byte[] lpx = new byte[lw * lh * 4], spx = new byte[lw * lh * 4];
                    Marshal.Copy(lbd.Scan0, lpx, 0, lpx.Length);

                    for (int y = 0; y < lh; y++) {
                        float vf = (float)y / lh;
                        // Diagonal divider cleanly separates the angled triangle emblem from "FOOTBALL / CLUB" text!
                        float triCutX = lw * (0.315f - vf * 0.085f);
                        for (int x = 0; x < lw; x++) {
                            int i = (y * lw + x) * 4;
                            byte alpha = lpx[i + 3];
                            if (alpha == 0) continue;
                            float lum = (0.299f * lpx[i+2] + 0.587f * lpx[i+1] + 0.114f * lpx[i]) / 255f;
                            bool isTriangle = (x < triCutX);
                            float shade = 0.72f + 0.28f * (1f - vf) + 0.25f * lum;
                            if (isTriangle) {
                                lpx[i]     = Clamp(56f * shade);
                                lpx[i + 1] = Clamp(122f * shade);
                                lpx[i + 2] = Clamp(24f * shade);
                            } else {
                                lpx[i]     = Clamp(48f * shade);
                                lpx[i + 1] = Clamp(40f * shade);
                                lpx[i + 2] = Clamp(32f * shade);
                            }
                            spx[i] = 95; spx[i + 1] = 100; spx[i + 2] = 98;
                            spx[i + 3] = Clamp(alpha * 0.22f);
                        }
                    }
                    Marshal.Copy(lpx, 0, lbd.Scan0, lpx.Length);
                    Marshal.Copy(spx, 0, sbd.Scan0, spx.Length);
                    darkLogo.UnlockBits(lbd);
                    shadLogo.UnlockBits(sbd);

                    using (Graphics g = Graphics.FromImage(bmp)) {
                        g.SmoothingMode = SmoothingMode.AntiAlias;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        for (int k = 1; k <= 7; k++) g.DrawImage(shadLogo, lx + k * 0.7f, ly + k * 2.1f);
                        g.DrawImage(darkLogo, lx, ly);
                        using (LinearGradientBrush bar = new LinearGradientBrush(
                            new PointF(cx - 88, ly + lh + 18), new PointF(cx + 88, ly + lh + 18),
                            Color.FromArgb(0, 20, 185, 92), Color.FromArgb(0, 20, 185, 92))) {
                            ColorBlend cb = new ColorBlend(3);
                            cb.Positions = new float[] { 0f, 0.5f, 1f };
                            cb.Colors = new Color[] {
                                Color.FromArgb(0, 20, 185, 92),
                                Color.FromArgb(225, 20, 195, 96),
                                Color.FromArgb(0, 20, 185, 92)
                            };
                            bar.InterpolationColors = cb;
                            g.FillRectangle(bar, cx - 88, ly + lh + 18, 176, 3.5f);
                        }
                    }
                }
            }
            bmp.Save(outPath, ImageFormat.Png);
        }
    }

    // 2. Wider radial matte-black shatter core mask (completely hides dispersing gray watermark shards while vivid green sparks shine on top!)
    public static void BuildShatterMaskOverlay(string outPath) {
        const int W = 1280, H = 720;
        const float cx = 640f, cy = 365f;
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            for (int y = 0; y < H; y++) {
                float dy = (y - cy) / 215f;
                for (int x = 0; x < W; x++) {
                    float dx = (x - cx) / 335f;
                    float d = (float)Math.Sqrt(dx * dx + dy * dy);
                    if (d >= 1.35f) continue;
                    float a = (d <= 0.88f) ? 1f : 1f - ((d - 0.88f) / 0.47f);
                    a = a * a * (3f - 2f * a);
                    int i = (y * W + x) * 4;
                    px[i] = 4; px[i + 1] = 6; px[i + 2] = 5;
                    px[i + 3] = Clamp(a * 255f);
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(outPath, ImageFormat.Png);
        }
    }

    // 3. Per-frame dynamic VFX cleanup of "PRESTIGIOUS LLEAGUES" -> "PRESTIGIOUS LEAGUES"
    //    Operates on each extracted frame (n = 336..460), tracking exact camera zoom, diagonal wipe & fade-out brightness!
    public static int CleanLeaguesSequence(string framesDir) {
        string[] files = Directory.GetFiles(framesDir, "f_*.png");
        Array.Sort(files, StringComparer.Ordinal);
        int edited = 0;

        // Track last known LINE 2 geometry for graceful handling during late fade-out near black
        int lastY0 = 143, lastY1 = 185;
        int lastPX0 = 259, lastPX1 = 703, lastL2X0 = 757, lastL2X1 = 1055;
        bool haveLast = false;

        foreach (string path in files) {
            byte[] fileBytes = File.ReadAllBytes(path);
            using (MemoryStream ms = new MemoryStream(fileBytes))
            using (Bitmap srcBmp = new Bitmap(ms))
            using (Bitmap bmp = new Bitmap(srcBmp.Width, srcBmp.Height, PixelFormat.Format32bppArgb)) {
                using (Graphics g = Graphics.FromImage(bmp)) { g.DrawImage(srcBmp, 0, 0, srcBmp.Width, srcBmp.Height); }
                int W = bmp.Width, H = bmp.Height;
                BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                byte[] orig = new byte[W * H * 4];
                Marshal.Copy(bd.Scan0, orig, 0, orig.Length);

                // Step A: Detect if the bright green diagonal wipe bar is currently on screen by scanning top strip y=8..38
                int wipeLeft = W + 100;
                for (int x = 0; x < W; x++) {
                    int gHits = 0;
                    for (int y = 8; y < 38; y += 3) {
                        int i = (y * W + x) * 4;
                        if (orig[i + 1] - Math.Max(orig[i], orig[i + 2]) > 90) gHits++;
                    }
                    if (gHits >= 7) { wipeLeft = x; break; }
                }

                // Wait until the diagonal wipe bar's left edge (at y=165, shifted ~-48px left of y=23 due to 22-deg slant) passes "LLEAGUES" start (~720px)!
                // Before x_wipe_at_line2 passes ~700, ONLY "PRESTIGIOUS" is visible (already spelled right!) and "LLEAGUES" is hidden behind the wipe bar!
                int wipeAtLine2 = (wipeLeft < W) ? (wipeLeft - 52) : W;
                if (wipeAtLine2 < 705) {
                    bmp.UnlockBits(bd);
                    continue;
                }

                // Step B: Find exact LINE 1 & LINE 2 vertical bands in x=220..Math.Min(1095, wipeAtLine2-14), y=45..235
                int scanMaxX = Math.Min(1095, wipeAtLine2 - 14);
                int[] rowCounts = new int[240];
                int peakGreen = 0;
                for (int y = 45; y < 235; y++) {
                    int rOff = y * W * 4;
                    int cnt = 0;
                    for (int x = 220; x <= scanMaxX; x++) {
                        int i = rOff + x * 4;
                        int gEx = orig[i + 1] - Math.Max(orig[i], orig[i + 2]);
                        if (gEx > peakGreen) peakGreen = gEx;
                        if (gEx > 18) cnt++;
                    }
                    rowCounts[y] = cnt;
                }

                if (peakGreen < 14) {
                    // Already faded completely to black
                    bmp.UnlockBits(bd);
                    continue;
                }

                // Dynamic threshold scales with fade-out brightness!
                int gThresh = Math.Max(8, (int)(peakGreen * 0.22f));
                for (int y = 45; y < 235; y++) {
                    int rOff = y * W * 4;
                    int cnt = 0;
                    for (int x = 220; x <= scanMaxX; x++) {
                        int i = rOff + x * 4;
                        if (orig[i + 1] - Math.Max(orig[i], orig[i + 2]) >= gThresh) cnt++;
                    }
                    rowCounts[y] = cnt;
                }

                // Collect contiguous vertical bands with >= 35 green pixels/row (Band 0 = THE WORLD'S MOST, Band 1 = PRESTIGIOUS LLEAGUES)
                var vBands = new List<int[]>();
                bool inB = false; int bs = 0;
                for (int y = 45; y < 235; y++) {
                    if (rowCounts[y] >= 35 && !inB) { inB = true; bs = y; }
                    else if (rowCounts[y] < 35 && inB) { inB = false; if (y - bs >= 18) vBands.Add(new int[] { bs, y - 1 }); }
                }
                if (inB && 235 - bs >= 18) vBands.Add(new int[] { bs, 234 });

                if (vBands.Count < 2) {
                    bmp.UnlockBits(bd);
                    continue;
                }

                int y0 = vBands[1][0], y1 = vBands[1][1];
                // Step C: Find individual horizontal character spans inside LINE 2 (y0..y1)
                var xSpans = new List<int[]>();
                bool inX = false; int xs = 0;
                for (int x = 215; x <= scanMaxX; x++) {
                    bool hit = false;
                    for (int y = y0; y <= y1; y++) {
                        int i = (y * W + x) * 4;
                        if (orig[i + 1] - Math.Max(orig[i], orig[i + 2]) >= gThresh) { hit = true; break; }
                    }
                    if (hit && !inX) { inX = true; xs = x; }
                    else if (!hit && inX) { inX = false; if (x - xs >= 4) xSpans.Add(new int[] { xs, x - 1 }); }
                }
                if (inX && scanMaxX - xs >= 4) xSpans.Add(new int[] { xs, scanMaxX });

                // Find the widest inter-word gap between "PRESTIGIOUS" (left) and "LLEAGUES" (right, x ~ 660..760)
                int wordIdx = -1, bestGap = 0;
                for (int s = 0; s < xSpans.Count - 1; s++) {
                    int gap = xSpans[s + 1][0] - xSpans[s][1];
                    int mid = (xSpans[s][1] + xSpans[s + 1][0]) / 2;
                    if (mid >= 655 && mid <= 765 && gap > bestGap) { bestGap = gap; wordIdx = s; }
                }

                int pX0, pX1, l2X0, l2X1;
                if (wordIdx >= 0 && wordIdx + 2 < xSpans.Count) {
                    // xSpans[0..wordIdx] = PRESTIGIOUS; xSpans[wordIdx+1] = duplicate first 'L'; xSpans[wordIdx+2..end] = LEAGUES (or partial during wipe!)
                    pX0  = xSpans[0][0];
                    pX1  = xSpans[wordIdx][1];
                    l2X0 = xSpans[wordIdx + 2][0];
                    l2X1 = xSpans[xSpans.Count - 1][1];
                    // During wipe reveal while 'S' isn't revealed yet, still shift cleanly left by exact first-'L' width!
                    if (wipeAtLine2 >= W) {
                        lastY0 = y0; lastY1 = y1; lastPX0 = pX0; lastPX1 = pX1; lastL2X0 = l2X0; lastL2X1 = l2X1; haveLast = true;
                    }
                } else if (haveLast && wipeAtLine2 >= W) {
                    y0 = lastY0; y1 = lastY1; pX0 = lastPX0; pX1 = lastPX1; l2X0 = lastL2X0; l2X1 = lastL2X1;
                } else if (wordIdx >= 0 && wordIdx + 1 < xSpans.Count && wipeAtLine2 < W) {
                    // Wipe bar is literally on the duplicate first 'L' right now -> erase just that first 'L' cleanly!
                    pX0 = xSpans[0][0]; pX1 = xSpans[wordIdx][1];
                    l2X0 = scanMaxX; l2X1 = scanMaxX - 1;
                } else {
                    bmp.UnlockBits(bd);
                    continue;
                }

                // Compute exact clean shift:
                // Full phrase width without first 'L' is (pX1 - pX0) + space + (l2X1 - l2X0).
                // Simply shifting LEAGUES left by (l2X0 - firstLX0) - halfShift and PRESTIGIOUS right by +halfShift keeps exact centering!
                int firstLW = (wordIdx >= 0 && wordIdx + 2 < xSpans.Count) ? (xSpans[wordIdx + 2][0] - xSpans[wordIdx + 1][0]) : (l2X0 - pX1 - 16);
                int shiftRightP = (wipeAtLine2 >= W) ? Math.Max(0, firstLW / 2 - 14) : 0; // +3px when full line revealed (keeps PRESTIGIOUS rock-steady during wipe!)
                int shiftLeftL  = -(firstLW - shiftRightP); // Removes exact first 'L' width!

                byte[] work = (byte[])orig.Clone();
                int py0 = Math.Max(4, y0 - 5), py1 = Math.Min(H - 5, y1 + 5);
                int clearX0 = Math.Max(4, pX0 - 8);
                int clearX1 = Math.Min(scanMaxX, Math.Max(l2X1 + 10, (wordIdx >= 0 && wordIdx + 1 < xSpans.Count ? xSpans[wordIdx + 1][1] + 10 : l2X1 + 10)));

                // Step D: Erase original LINE 2 cleanly using smooth vertical interpolation of THAT FRAME'S exact background above & below!
                for (int y = py0; y <= py1; y++) {
                    float ty = (float)(y - py0) / Math.Max(1, py1 - py0);
                    int yTop = Math.Max(0, py0 - 3), yBot = Math.Min(H - 1, py1 + 3);
                    for (int x = clearX0; x <= clearX1; x++) {
                        int iT = (yTop * W + x) * 4, iB = (yBot * W + x) * 4, di = (y * W + x) * 4;
                        work[di]     = Clamp(orig[iT]     * (1f - ty) + orig[iB]     * ty);
                        work[di + 1] = Clamp(orig[iT + 1] * (1f - ty) + orig[iB + 1] * ty);
                        work[di + 2] = Clamp(orig[iT + 2] * (1f - ty) + orig[iB + 2] * ty);
                    }
                }

                // Step E: Composite THAT FRAME'S exact zoomed/faded green letters ("PRESTIGIOUS" & "LEAGUES") back onto clean background!
                float normDenom = Math.Max(22f, peakGreen * 0.78f);
                Action<int, int, int> pasteRange = (sx0, sx1, dxShift) => {
                    if (sx1 < sx0) return;
                    for (int y = py0 + 1; y <= py1 - 1; y++) {
                        for (int sx = sx0; sx <= sx1; sx++) {
                            int si = (y * W + sx) * 4;
                            float sb = orig[si], sg = orig[si + 1], sr = orig[si + 2];
                            float gEx = sg - Math.Max(sr, sb);
                            if (gEx <= 4f) continue;
                            int dx = sx + dxShift;
                            if (dx < clearX0 || dx > clearX1) continue;
                            int di = (y * W + dx) * 4;
                            float m = Math.Min(1f, (gEx - 4f) / normDenom);
                            work[di]     = Clamp(work[di]     * (1f - m) + sb * m);
                            work[di + 1] = Clamp(work[di + 1] * (1f - m) + sg * m);
                            work[di + 2] = Clamp(work[di + 2] * (1f - m) + sr * m);
                        }
                    }
                };
                pasteRange(pX0 - 3, pX1 + 3, shiftRightP);
                pasteRange(l2X0 - 3, Math.Min(scanMaxX, l2X1 + 3), shiftLeftL);

                Marshal.Copy(work, 0, bd.Scan0, work.Length);
                bmp.UnlockBits(bd);
                bmp.Save(path, ImageFormat.Png);
                edited++;
            }
        }
        return edited;
    }
}
"@
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("pes2017_introfix_" + [System.Guid]::NewGuid().ToString('N').Substring(0,8))
$seqDir = Join-Path $tmpDir 'seq'
New-Item -ItemType Directory -Force -Path $seqDir | Out-Null

try {
    # Guard: fix_intro_video.ps1 targets the 20s (480-frame) default intro; if user replaced intro_video.mp4 with a shorter custom clip, copy verbatim safely!
    $ffp = Get-Command ffprobe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
    if (-not $ffp) {
        $wgp = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffprobe.exe'
        if (Test-Path -LiteralPath $wgp) { $ffp = $wgp }
    }
    if ($ffp) {
        $durRaw = (& $ffp -v error -show_entries format=duration -of default=nw=1:nk=1 $inMp4 2>$null | Out-String).Trim()
        $durVal = 0.0
        if ([double]::TryParse($durRaw, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$durVal) -and $durVal -lt 19.5) {
            Copy-Item -LiteralPath $inMp4 -Destination $outMp4 -Force
            Write-Output "Custom intro video terdeteksi (${durVal}s < 19.5s); melewati cleanup VFX bawaan dan menyalin langsung -> $outMp4"
            return
        }
    }
    $medPng = Join-Path $tmpDir 'medallion_overlay.png'
    $shtPng = Join-Path $tmpDir 'shatter_mask.png'

    Write-Output "Building Scene 1 overlays (r=230px FOOTBALL CLUB medallion & shatter core mask)..."
    [IntroVfxCleaner]::BuildMedallionOverlay($logoPng, $medPng)
    [IntroVfxCleaner]::BuildShatterMaskOverlay($shtPng)

    Write-Output "Extracting Scene 2 frames (n=336..460, 14.00..19.16s, uniform RGBA) for per-frame zoom-accurate typo cleanup..."
    & $ffm -y -v error -i $inMp4 -vf "select='between(n,336,460)',format=rgba" -fps_mode passthrough (Join-Path $seqDir 'f_%04d.png')
    if ($LASTEXITCODE -ne 0) { throw "Gagal mengekstrak frame Scene 2." }

    $edCount = [IntroVfxCleaner]::CleanLeaguesSequence($seqDir)
    Write-Output "Cleaned $edCount zoom-tracked frames of 'PRESTIGIOUS LLEAGUES' -> 'PRESTIGIOUS LEAGUES'!"

    Write-Output "Pass 1: Compositing Scene 1 (FOOTBALL CLUB medallion + 3D green crystal shatter)..."
    $tmpS1 = Join-Path $tmpDir 'scene1_done.mp4'
    $fc1 = @(
        "[0:v]format=gbrp,split=3[vb][vg1][vg2];",
        # Isolate ONLY solid vivid emerald crystal laser blades & sparks (rejects pale mint-green lit white text!)
        "[vg1]colorchannelmixer=rr=0:rg=0:rb=0:gr=-1.0:gg=1.0:gb=-0.6:br=0:bg=0:bb=0,extractplanes=g,lut=y='clip((val-28)*8,0,255)',format=gray[gmask];",
        "[1:v]format=rgba,fade=t=in:st=5.66:d=0.28:alpha=1,fade=t=out:st=9.02:d=0.14:alpha=1[med];",
        "[2:v]format=rgba,fade=t=in:st=9.00:d=0.12:alpha=1,fade=t=out:st=9.56:d=0.18:alpha=1[sht];",
        "[vb][med]overlay=0:0:format=gbrp:shortest=1:enable='between(t,5.64,9.20)'[s1a];",
        "[s1a][sht]overlay=0:0:format=gbrp:shortest=1:enable='between(t,8.98,9.76)'[s1b];",
        "[s1b][vg2][gmask]maskedmerge=enable='between(t,8.02,9.76)',format=yuv420p[vout]"
    ) -join ''

    & $ffm -y -v error `
        -i $inMp4 `
        -loop 1 -r 24 -i $medPng `
        -loop 1 -r 24 -i $shtPng `
        -filter_complex $fc1 `
        -map "[vout]" -an `
        -c:v libx264 -crf 12 -preset ultrafast -pix_fmt yuv420p `
        $tmpS1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $tmpS1)) { throw "FFmpeg Pass 1 gagal." }

    Write-Output "Pass 2: Splicing 125 cleaned Scene 2 frames (n=336..460) + original 48kHz audio into intro_video_clean.mp4..."
    # Independent inputs for pre (0..335), cleaned Scene 2 (336..460), and post (461..end) -> zero split deadlock, exact 480 frames (20.000s)!
    $fc2 = @(
        "[0:v]trim=start_frame=0:end_frame=336,settb=1/24,setpts=N,format=yuv420p[vpre];",
        "[1:v]settb=1/24,setpts=N,format=yuv420p[vs2];",
        "[2:v]trim=start_frame=461,settb=1/24,setpts=N,format=yuv420p[vpost];",
        "[vpre][vs2][vpost]concat=n=3:v=1:a=0,format=yuv420p[vout]"
    ) -join ''

    & $ffm -y -v error `
        -i $tmpS1 `
        -framerate 24 -i (Join-Path $seqDir 'f_%04d.png') `
        -i $tmpS1 `
        -i $inMp4 `
        -filter_complex $fc2 `
        -map "[vout]" -map "3:a?" `
        -c:v libx264 -crf 16 -preset fast -pix_fmt yuv420p `
        -c:a copy `
        $outMp4

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outMp4)) {
        throw "FFmpeg gagal merender intro_video_clean.mp4"
    }
    $mb = [Math]::Round((Get-Item -LiteralPath $outMp4).Length / 1MB, 2)
    Write-Output "Selesai! intro_video_clean.mp4 ($mb MB) berhasil dibuat 100% bersih!"
} finally {
    if (Test-Path -LiteralPath $tmpDir) { Remove-Item -LiteralPath $tmpDir -Recurse -Force }
}
