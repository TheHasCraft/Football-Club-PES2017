<#
  PES 2017 - Authentic FOOTBALL CLUB Flat Brand Extractor (White / Football Club Green / Matte Black - ZERO Silver!)
  Reads assets\logo_football_club_transparent.png (read-only), isolates the exact connected-component
  Triangle Icon vs stacked italic "FOOTBALL CLUB" wordmark, and emits crisp flat-colorized anti-aliased PNGs
  into assets\brand_flat\ for shared use across Packages A, C, and D.
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcBrandExtractor').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.IO;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcBrandExtractor {
    static Color ParseHex(string hex) {
        hex = hex.Trim().TrimStart('#');
        return Color.FromArgb(255,
            Convert.ToInt32(hex.Substring(0, 2), 16),
            Convert.ToInt32(hex.Substring(2, 2), 16),
            Convert.ToInt32(hex.Substring(4, 2), 16));
    }

    public static void BuildAllFlatVariants(string srcLogoPath, string outDir, string accentHex, string obsidianHex) {
        if (!File.Exists(srcLogoPath)) throw new FileNotFoundException("Missing brand logo PNG", srcLogoPath);
        Directory.CreateDirectory(outDir);

        using (var src = new Bitmap(srcLogoPath)) {
            int W = src.Width, H = src.Height;
            var bd = src.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            src.UnlockBits(bd);

            // Extract alpha channel & separate Icon (triangle components) vs Text ("FOOTBALL CLUB") via exact BFS!
            byte[] alpha = new byte[W * H];
            for (int i = 0; i < W * H; i++) alpha[i] = px[i * 4 + 3];

            bool[] vis = new bool[W * H];
            byte[] partId = new byte[W * H]; // 1 = Triangle Icon, 2 = FOOTBALL CLUB Text

            int[] dx = new int[] { -1, 1, 0, 0 };
            int[] dy = new int[] { 0, 0, -1, 1 };
            var q = new Queue<int>();

            int iMinX = W, iMaxX = -1, iMinY = H, iMaxY = -1;
            int fMinX = W, fMaxX = -1, fMinY = H, fMaxY = -1;
            var components = new List<Tuple<List<int>, int>>();

            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int idx = y * W + x;
                    if (vis[idx] || alpha[idx] <= 8) continue;

                    var comp = new List<int>();
                    int x0 = x, x1 = x, y0 = y, y1 = y;
                    vis[idx] = true;
                    q.Enqueue(idx);
                    while (q.Count > 0) {
                        int p = q.Dequeue();
                        comp.Add(p);
                        int cx = p % W, cy = p / W;
                        if (cx < x0) x0 = cx; if (cx > x1) x1 = cx;
                        if (cy < y0) y0 = cy; if (cy > y1) y1 = cy;
                        for (int k = 0; k < 4; k++) {
                            int nx = cx + dx[k], ny = cy + dy[k];
                            if (nx < 0 || nx >= W || ny < 0 || ny >= H) continue;
                            int ni = ny * W + nx;
                            if (!vis[ni] && alpha[ni] > 8) {
                                vis[ni] = true;
                                q.Enqueue(ni);
                            }
                        }
                    }
                    if (x0 < fMinX) fMinX = x0; if (x1 > fMaxX) fMaxX = x1;
                    if (y0 < fMinY) fMinY = y0; if (y1 > fMaxY) fMaxY = y1;
                    components.Add(Tuple.Create(comp, x0));
                }
            }

            if (fMaxX < fMinX || fMaxY < fMinY) {
                throw new InvalidDataException("Brand logo PNG contains no visible pixels: " + srcLogoPath);
            }

            // Proportional icon/text split: left ~22% of logo width isolates the icon (verified on 656x175 default logo);
            // falls back gracefully to the full logo bounding box if user uploads a custom single-mark or centered logo!
            int iconSplitX = fMinX + (int)Math.Round((fMaxX - fMinX + 1) * 0.22);
            foreach (var entry in components) {
                byte pid = (byte)((entry.Item2 < iconSplitX) ? 1 : 2);
                foreach (int p in entry.Item1) {
                    partId[p] = pid;
                    if (pid == 1) {
                        int cx = p % W, cy = p / W;
                        if (cx < iMinX) iMinX = cx; if (cx > iMaxX) iMaxX = cx;
                        if (cy < iMinY) iMinY = cy; if (cy > iMaxY) iMaxY = cy;
                    }
                }
            }
            if (iMaxX < iMinX || iMaxY < iMinY) {
                // Custom logo with no left-side isolated emblem -> treat entire logo as both icon & lockup cleanly!
                iMinX = fMinX; iMaxX = fMaxX; iMinY = fMinY; iMaxY = fMaxY;
                for (int i = 0; i < partId.Length; i++) if (partId[i] != 0) partId[i] = 1;
            }

            // Include subtle 1-8 alpha anti-aliased fringe pixels by assigning them to their nearest labeled neighbor!
            for (int y = 1; y < H - 1; y++) {
                for (int x = 1; x < W - 1; x++) {
                    int idx = y * W + x;
                    if (partId[idx] == 0 && alpha[idx] > 0) {
                        for (int k = 0; k < 4; k++) {
                            byte np = partId[(y + dy[k]) * W + (x + dx[k])];
                            if (np != 0) { partId[idx] = np; break; }
                        }
                    }
                }
            }

            // Helper to save cropped flat-recolored PNG (pure alpha -> flat RGB, ZERO silver metallic gradient!)
            Action<string, int, int, int, int, Color, Color, bool> emit = (name, x0, y0, x1, y1, cIcon, cText, iconOnly) => {
                int pad = 2;
                int rx0 = Math.Max(0, x0 - pad), ry0 = Math.Max(0, y0 - pad);
                int rx1 = Math.Min(W - 1, x1 + pad), ry1 = Math.Min(H - 1, y1 + pad);
                int ow = rx1 - rx0 + 1, oh = ry1 - ry0 + 1;
                byte[] ob = new byte[ow * oh * 4];
                for (int yy = 0; yy < oh; yy++) {
                    for (int xx = 0; xx < ow; xx++) {
                        int si = (ry0 + yy) * W + (rx0 + xx);
                        byte pid = partId[si];
                        if (pid == 0 || (iconOnly && pid != 1)) continue;
                        byte a = alpha[si];
                        if (a == 0) continue;
                        Color c = (pid == 1) ? cIcon : cText;
                        int di = (yy * ow + xx) * 4;
                        ob[di]     = c.B;
                        ob[di + 1] = c.G;
                        ob[di + 2] = c.R;
                        ob[di + 3] = (byte)((a * c.A) / 255);
                    }
                }
                using (var bmp = new Bitmap(ow, oh, PixelFormat.Format32bppArgb)) {
                    var obd = bmp.LockBits(new Rectangle(0, 0, ow, oh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(ob, 0, obd.Scan0, ob.Length);
                    bmp.UnlockBits(obd);
                    bmp.Save(Path.Combine(outDir, name), ImageFormat.Png);
                }
            };

            Color white   = Color.FromArgb(255, 255, 255, 255);
            Color eaGreen = ParseHex(accentHex);
            Color black   = ParseHex(obsidianHex);

            // Standalone Triangle Icon variants (exact design from logo_football_club_transparent.png)
            emit("icon_white.png",        iMinX, iMinY, iMaxX, iMaxY, white,   white,   true);
            emit("icon_green.png",        iMinX, iMinY, iMaxX, iMaxY, eaGreen, eaGreen, true);
            emit("icon_black.png",        iMinX, iMinY, iMaxX, iMaxY, black,   black,   true);

            // Full Lockup variants actively used across Chrome, Broadcast, Adboards & 3D Rooms
            emit("lockup_white.png",       fMinX, fMinY, fMaxX, fMaxY, white,   white,   false);
            emit("lockup_green_white.png", fMinX, fMinY, fMaxX, fMaxY, eaGreen, white,   false);
        }
    }
}
"@
}

$modRoot  = Split-Path -Parent $PSScriptRoot
$theme    = Get-ModThemeConfig -ModRoot $modRoot
$srcLogo  = Join-Path $modRoot 'assets\logo_football_club_transparent.png'
$brandDir = Join-Path $modRoot 'assets\brand_flat'
[FcBrandExtractor]::BuildAllFlatVariants($srcLogo, $brandDir, $theme.colors.accentPrimary, $theme.colors.obsidian)
Write-Host "Generated 5 flat ($($theme.preset): $($theme.colors.accentPrimary)) FOOTBALL CLUB brand assets -> $brandDir" -ForegroundColor Green
