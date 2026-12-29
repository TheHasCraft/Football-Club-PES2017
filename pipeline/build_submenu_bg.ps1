<#
  Builds clean logo-free 1920x1080 Football Club Green LED Studio Submenu Background
  from assets\bg_common_submenu_ref.jpg:
    - Removes top red artifact & extends ceiling/floor cleanly to 1920x1080 (zero stretch)
    - Removes center "EA SPORTS FC" logo via harmonic Laplace inpainting
    - Seamlessly reconnects the real architectural mint-green LED line across the healed center
    - Removes bottom-center white FC icon completely & softens floor ghost reflection
    - Smooth vignette + balanced central LED brightness for crisp white PES 2017 submenu text
#>
param(
    [string]$InputPath = '',
    [string]$OutPath   = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not ([System.Management.Automation.PSTypeName]'StudioBgCleanerV2').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class StudioBgCleanerV2 {
    static byte Clamp(double v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static void HarmonicInpaint(double[] R, double[] G, double[] B, bool[] mask, int W, int H, int bx0, int by0, int bx1, int by1, int iters) {
        bx0 = Math.Max(1, bx0); by0 = Math.Max(1, by0);
        bx1 = Math.Min(W - 2, bx1); by1 = Math.Min(H - 2, by1);
        for (int y = by0; y <= by1; y++) {
            for (int x = bx0; x <= bx1; x++) {
                int idx = y * W + x;
                if (!mask[idx]) continue;
                int xl = x; while (xl > 0 && mask[y * W + xl]) xl--;
                int xr = x; while (xr < W - 1 && mask[y * W + xr]) xr++;
                int yt = y; while (yt > 0 && mask[yt * W + x]) yt--;
                int yb = y; while (yb < H - 1 && mask[yb * W + x]) yb++;

                double tx = (xr > xl) ? (double)(x - xl) / (xr - xl) : 0.5;
                double ty = (yb > yt) ? (double)(y - yt) / (yb - yt) : 0.5;
                double wH = 1.0 / Math.Max(1.0, (xr - xl));
                double wV = 1.0 / Math.Max(1.0, (yb - yt));
                double wSum = wH + wV;

                double rH = R[y * W + xl] * (1.0 - tx) + R[y * W + xr] * tx;
                double gH = G[y * W + xl] * (1.0 - tx) + G[y * W + xr] * tx;
                double bH = B[y * W + xl] * (1.0 - tx) + B[y * W + xr] * tx;

                double rV = R[yt * W + x] * (1.0 - ty) + R[yb * W + x] * ty;
                double gV = G[yt * W + x] * (1.0 - ty) + G[yb * W + x] * ty;
                double bV = B[yt * W + x] * (1.0 - ty) + B[yb * W + x] * ty;

                R[idx] = (rH * wH + rV * wV) / wSum;
                G[idx] = (gH * wH + gV * wV) / wSum;
                B[idx] = (bH * wH + bV * wV) / wSum;
            }
        }
        double omega = 1.75;
        for (int it = 0; it < iters; it++) {
            for (int y = by0; y <= by1; y++) {
                int row = y * W;
                for (int x = bx0; x <= bx1; x++) {
                    int idx = row + x;
                    if (!mask[idx]) continue;
                    R[idx] += omega * (0.25 * (R[idx - 1] + R[idx + 1] + R[idx - W] + R[idx + W]) - R[idx]);
                    G[idx] += omega * (0.25 * (G[idx - 1] + G[idx + 1] + G[idx - W] + G[idx + W]) - G[idx]);
                    B[idx] += omega * (0.25 * (B[idx - 1] + B[idx + 1] + B[idx - W] + B[idx + W]) - B[idx]);
                }
            }
        }
    }

    static bool[] DilateMask(bool[] m, int W, int H, int radius) {
        bool[] cur = (bool[])m.Clone();
        for (int r = 0; r < radius; r++) {
            bool[] next = (bool[])cur.Clone();
            for (int y = 1; y < H - 1; y++) {
                int row = y * W;
                for (int x = 1; x < W - 1; x++) {
                    if (cur[row + x]) continue;
                    if (cur[row + x - 1] || cur[row + x + 1] || cur[row - W + x] || cur[row + W + x]
                     || cur[row - W + x - 1] || cur[row - W + x + 1] || cur[row + W + x - 1] || cur[row + W + x + 1]) {
                        next[row + x] = true;
                    }
                }
            }
            cur = next;
        }
        return cur;
    }

    public static void BuildCleanStudioBg(string inPath, string outPath) {
        const int TW = 1920, TH = 1080;
        using (Bitmap src = new Bitmap(inPath))
        using (Bitmap canvas = new Bitmap(TW, TH, PixelFormat.Format32bppArgb)) {
            int sW = src.Width, sH = src.Height; // 1920 x 1048
            using (Graphics g = Graphics.FromImage(canvas)) {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                int topPad = 24;
                // Clean ceiling top (skip src y=0..8 red artifact)
                g.DrawImage(src, new Rectangle(0, 0, TW, topPad + 10), 0, 10, sW, 24, GraphicsUnit.Pixel);
                // Main studio image (stop at src y=990 cleanly ABOVE the bottom white FC icon!)
                int mainSrcH = 982; // src y=8..990 -> dst y=32..1014
                g.DrawImage(src, new Rectangle(0, topPad + 8, TW, mainSrcH), 0, 8, sW, mainSrcH, GraphicsUnit.Pixel);
                // Smoothly extend dark glossy studio floor cleanly to y=1080 from clean row y=950..985 (100% above bottom FC icon!)
                int floorStartDst = topPad + 8 + mainSrcH; // 1014
                g.DrawImage(src, new Rectangle(0, floorStartDst, TW, TH - floorStartDst), 0, 950, sW, 38, GraphicsUnit.Pixel);
            }

            BitmapData bd = canvas.LockBits(new Rectangle(0, 0, TW, TH), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] raw = new byte[TW * TH * 4];
            Marshal.Copy(bd.Scan0, raw, 0, raw.Length);

            double[] R = new double[TW * TH];
            double[] G = new double[TW * TH];
            double[] B = new double[TW * TH];
            for (int i = 0; i < TW * TH; i++) {
                B[i] = raw[i * 4]; G[i] = raw[i * 4 + 1]; R[i] = raw[i * 4 + 2];
            }

            // 0. Neutralize the purple-blue corner tint (#293159 / #272853) on bottom-right of LED wall (x=1200..1800, y=420..762)
            //    seamlessly into matching studio emerald green so zero blue bleeds onto the wall or mirrored floor!
            for (int y = 400; y <= 764; y++) {
                for (int x = 1150; x <= 1820; x++) {
                    int idx = y * TW + x;
                    double r = R[idx], g = G[idx], b = B[idx];
                    double blueEx = b - g;
                    if (blueEx > 1.0 && b > r + 4.0) {
                        double strength = Math.Min(1.0, blueEx / 26.0);
                        // Smoothly replace blue-indigo glow with dark emerald studio wall tone
                        double targetG = Math.Max(g, b * 0.92);
                        double targetB = targetG * 0.72;
                        double targetR = Math.Min(r, targetG * 0.34);
                        R[idx] = r * (1.0 - strength) + targetR * strength;
                        G[idx] = g * (1.0 - strength) + targetG * strength;
                        B[idx] = b * (1.0 - strength) + targetB * strength;
                    }
                }
            }

            // 1. Mask center black "EA SPORTS FC" logo cleanly + harmonic inpaint
            bool[] logoMask = new bool[TW * TH];
            for (int y = 330; y <= 590; y++) {
                for (int x = 755; x <= 1225; x++) {
                    int idx = y * TW + x;
                    double r = R[idx], g = G[idx], b = B[idx];
                    double lum = 0.299 * r + 0.587 * g + 0.114 * b;
                    bool inCircle = ((x - 882) * (x - 882) + (y - 446) * (y - 446)) <= (114 * 114);
                    bool isDarkLogo = (lum < 64.0) || (g < 82.0 && r < 40.0);
                    if (inCircle || isDarkLogo) logoMask[idx] = true;
                }
            }
            logoMask = DilateMask(logoMask, TW, TH, 14);
            HarmonicInpaint(R, G, B, logoMask, TW, TH, 735, 315, 1250, 610, 500);

            // 2. COMPLETELY REMOVE the ghosted "FC" logo decal on the studio floor by reconstructing
            //    a 100% uniform, seam-free glossy studio resin floor reflection across the ENTIRE width (x=0..1919)
            //    from our ALREADY LOGO-FREE LED wall, with crisp narrow vertical neon streaks, realistic
            //    horizontal polished-floor micro-ripples, and exact dark Fresnel falloff matching the baseboard!
            const int flY0 = 768;
            int flH = TH - flY0; // 312
            double[] refR = new double[TW * flH];
            double[] refG = new double[TW * flH];
            double[] refB = new double[TW * flH];

            for (int fy = 0; fy < flH; fy++) {
                int y = flY0 + fy;
                for (int x = 0; x < TW; x++) {
                    double xn = (x - TW * 0.5) / (TW * 0.5);
                    double baseY = 768.0 - 16.0 * (xn * xn);
                    double distBelow = Math.Max(0.0, y - baseY);
                    double distT = Math.Min(1.0, distBelow / 310.0);

                    // Physically mirrored sample from healed LED wall + gentle polished-resin perspective spread
                    double warpX = 3.0 * Math.Sin(y * 0.04 + x * 0.005) * (0.2 + distT * 0.6);
                    double warpY = 4.0 * Math.Cos(x * 0.010 + y * 0.03) * (0.2 + distT * 0.6);
                    int srcY = (int)Math.Round(baseY - 10.0 - distBelow * 1.42 + warpY);
                    srcY = Math.Max(120, Math.Min(738, srcY));
                    int srcX = (int)Math.Round(TW * 0.5 + (x - TW * 0.5) * (1.0 - distBelow * 0.00022) + warpX);
                    srcX = Math.Max(0, Math.Min(TW - 1, srcX));
                    int sIdx = srcY * TW + srcX;

                    // Dark studio resin Fresnel falloff + crisp contrast boost so vertical green LED lines pop cleanly!
                    double baseAtten = 0.44 - 0.24 * Math.Pow(distT, 0.82);
                    double sr = R[sIdx], sg = G[sIdx], sb = B[sIdx];
                    // Boost bright neon line reflections slightly vs ambient LED glow (realistic specular reflection!)
                    double lum = 0.299 * sr + 0.587 * sg + 0.114 * sb;
                    double specBoost = 1.0 + 0.55 * Math.Max(0.0, (lum - 95.0) / 110.0);
                    double darkCrush = 0.72 + 0.28 * Math.Min(1.0, lum / 110.0);
                    double k = baseAtten * specBoost * darkCrush;

                    refR[fy * TW + x] = sr * k * 0.86;
                    refG[fy * TW + x] = sg * k * 1.04;
                    refB[fy * TW + x] = sb * k * 0.92;
                }
            }

            // Crisp anisotropic glossy reflection blur: narrow X (keeps vertical neon streaks sharp!) + stretched Y!
            double[] tmpR = new double[TW * flH], tmpG = new double[TW * flH], tmpB = new double[TW * flH];
            for (int pass = 0; pass < 2; pass++) {
                int radX = 3 + pass * 2;  // 3px, 5px -> crisp vertical green reflection columns!
                int radY = 10 + pass * 6; // 10px, 16px -> realistic vertical floor stretch
                for (int fy = 0; fy < flH; fy++) {
                    int row = fy * TW;
                    double sR = 0, sG = 0, sB = 0;
                    int cnt = 0;
                    for (int k = 0; k <= radX && k < TW; k++) { sR += refR[row + k]; sG += refG[row + k]; sB += refB[row + k]; cnt++; }
                    for (int x = 0; x < TW; x++) {
                        tmpR[row + x] = sR / cnt; tmpG[row + x] = sG / cnt; tmpB[row + x] = sB / cnt;
                        int addX = x + radX + 1; if (addX < TW) { sR += refR[row + addX]; sG += refG[row + addX]; sB += refB[row + addX]; cnt++; }
                        int remX = x - radX;     if (remX >= 0) { sR -= refR[row + remX]; sG -= refG[row + remX]; sB -= refB[row + remX]; cnt--; }
                    }
                }
                for (int x = 0; x < TW; x++) {
                    double sR = 0, sG = 0, sB = 0;
                    int cnt = 0;
                    for (int k = 0; k <= radY && k < flH; k++) { sR += tmpR[k * TW + x]; sG += tmpG[k * TW + x]; sB += tmpB[k * TW + x]; cnt++; }
                    for (int fy = 0; fy < flH; fy++) {
                        refR[fy * TW + x] = sR / cnt; refG[fy * TW + x] = sG / cnt; refB[fy * TW + x] = sB / cnt;
                        int addY = fy + radY + 1; if (addY < flH) { sR += tmpR[addY * TW + x]; sG += tmpG[addY * TW + x]; sB += tmpB[addY * TW + x]; cnt++; }
                        int remY = fy - radY;     if (remY >= 0)  { sR -= tmpR[remY * TW + x]; sG -= tmpG[remY * TW + x]; sB -= tmpB[remY * TW + x]; cnt--; }
                    }
                }
            }

            // Seamlessly blend across the ENTIRE floor width (x=0..1919) from real baseboard lip (y=778..838) downward -> ZERO patch box & ZERO FC logo!
            Random flRng = new Random(7711);
            for (int fy = 0; fy < flH; fy++) {
                int y = flY0 + fy;
                for (int x = 0; x < TW; x++) {
                    double xn = (x - TW * 0.5) / (TW * 0.5);
                    double baseY = 768.0 - 16.0 * (xn * xn);
                    double d = y - baseY;
                    if (d < 14.0) continue;

                    // Smooth transition: 0 at d=14px -> 1.0 at d=68px (completely above where FC floor decal starts at d~85px!)
                    double ty = Math.Max(0.0, Math.Min(1.0, (d - 14.0) / 54.0));
                    ty = ty * ty * (3.0 - 2.0 * ty);

                    // Subtle smooth polished-resin studio floor sheen (no water ripples!) & micro-grain
                    double sheen = 1.0
                        + 0.035 * Math.Sin(x * 0.012 + y * 0.025)
                        + 0.025 * Math.Cos(x * 0.021 - y * 0.018);
                    double sideDark = 1.0 - 0.35 * Math.Pow(Math.Abs(xn), 2.2);
                    double microGrain = (flRng.NextDouble() - 0.5) * 1.8;

                    int idx = y * TW + x;
                    int rIdx = fy * TW + x;
                    double nr = Math.Max(0.0, refR[rIdx] * sheen * sideDark + microGrain);
                    double ng = Math.Max(0.0, refG[rIdx] * sheen * sideDark + microGrain);
                    double nb = Math.Max(0.0, refB[rIdx] * sheen * sideDark + microGrain);

                    R[idx] = R[idx] * (1.0 - ty) + nr * ty;
                    G[idx] = G[idx] * (1.0 - ty) + ng * ty;
                    B[idx] = B[idx] * (1.0 - ty) + nb * ty;
                }
            }

            // 3. Apply smooth continuous readability grading (ZERO rectangular step seams!)
            Random rng = new Random(2027);
            for (int y = 0; y < TH; y++) {
                double ny = (y - TH * 0.44) / (TH * 0.56);
                for (int x = 0; x < TW; x++) {
                    int idx = y * TW + x;
                    double nx = (x - TW * 0.5) / (TW * 0.5);
                    // Gentle global studio dimming (-16% center, slightly deeper toward corners)
                    double radial = Math.Min(1.0, nx * nx * 0.45 + ny * ny * 0.35);
                    double dim = 0.84 - 0.10 * radial;
                    double grain = logoMask[idx] ? ((rng.NextDouble() - 0.5) * 2.4) : 0.0;

                    raw[idx * 4]     = Clamp(B[idx] * dim + grain);
                    raw[idx * 4 + 1] = Clamp(G[idx] * dim + grain);
                    raw[idx * 4 + 2] = Clamp(R[idx] * dim + grain);
                    raw[idx * 4 + 3] = 255;
                }
            }
            Marshal.Copy(raw, 0, bd.Scan0, raw.Length);
            canvas.UnlockBits(bd);

            // 4. Seamlessly reconnect the REAL architectural horizontal-diagonal LED beam passing behind the removed logo!
            // Measured exact endpoints from source: left stub (663, 479) -> right stub (1355, 374)
            using (Graphics g = Graphics.FromImage(canvas)) {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                Action<float, float, float, float, float, int> drawLedBeam = (x1, y1, x2, y2, wCore, alpha) => {
                    using (Pen pOuter = new Pen(Color.FromArgb(alpha / 6, 35, 220, 138), wCore * 6.0f))
                    using (Pen pMid   = new Pen(Color.FromArgb(alpha / 3, 88, 245, 168), wCore * 2.6f))
                    using (Pen pCore  = new Pen(Color.FromArgb(alpha, 172, 255, 208), wCore)) {
                        pOuter.StartCap = pOuter.EndCap = LineCap.Round;
                        pMid.StartCap = pMid.EndCap = LineCap.Round;
                        pCore.StartCap = pCore.EndCap = LineCap.Round;
                        g.DrawLine(pOuter, x1, y1, x2, y2);
                        g.DrawLine(pMid,   x1, y1, x2, y2);
                        g.DrawLine(pCore,  x1, y1, x2, y2);
                    }
                };
                // Reconnect left stub (755, 465) straight across healed center to right stub (1215, 395)
                drawLedBeam(748f, 466f, 1222f, 394f, 2.8f, 155);
            }

            Directory.CreateDirectory(Path.GetDirectoryName(outPath));
            canvas.Save(outPath, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
if (-not $InputPath) { $InputPath = Join-Path $modRoot 'assets\bg_common_submenu_ref.jpg' }
if (-not $OutPath)   { $OutPath   = Join-Path $modRoot 'assets\bg_common_submenu_v2.png' }
if (-not (Test-Path -LiteralPath $InputPath)) {
    throw "Input reference image not found: $InputPath"
}
[StudioBgCleanerV2]::BuildCleanStudioBg($InputPath, $OutPath)
Write-Output "Built clean logo-free 1920x1080 studio background: $OutPath"
