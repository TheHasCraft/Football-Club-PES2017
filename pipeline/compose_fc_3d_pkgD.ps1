<#
  PES 2017 - Authentic Football Club 3D Rooms, Podium, Sub Board & Pro Match Balls (Package D)
  Clean realistic broadcast aesthetic (matte charcoal architectural triangle lattice + subtle white/silver FOOTBALL CLUB branding + realistic physical materials, zero cheesy glowing laser lines):
    1. Press Conference & Transfer Studios (dt12): Matte charcoal + subtle geometric wireframe lattice + understated silver-white FOOTBALL CLUB media backdrop
    2. Winners Podium, Trophy Stand & MVP Boards (dt12): Matte charcoal velvet carpet, brushed gunmetal rails, minimal silver+green FC trophy plaque
    3. 4th Official Electronic Substitution Board (dt12): Clean high-contrast Green IN / Red OUT LED digits
    4. Generic Default Match Balls (dt15): Realistic Pearl White + Matte Carbon Black + refined Football Club Emerald Green (#0FD662) + FC mark (ball018, ball000, ball016)
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"
. "$PSScriptRoot\dds_compiler.ps1"

if (-not ([System.Management.Automation.PSTypeName]'Fc3dPkgD').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class Fc3dPkgD {
    static Graphics HQ(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static Color ParseHex(string hex) {
        hex = (hex ?? "#11E86A").Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(255, 17, 232, 106);
        return Color.FromArgb(255, Convert.ToInt32(hex.Substring(0,2),16), Convert.ToInt32(hex.Substring(2,2),16), Convert.ToInt32(hex.Substring(4,2),16));
    }

    static void DrawBrandFit(Graphics g, string pngPath, float x, float y, float w, float h, float opacity) {
        using (var img = new Bitmap(pngPath)) {
            float sc = Math.Min(w / img.Width, h / img.Height);
            float dw = img.Width * sc, dh = img.Height * sc;
            float dx = x + (w - dw) * 0.5f, dy = y + (h - dh) * 0.5f;
            if (opacity >= 0.999f) {
                g.DrawImage(img, dx, dy, dw, dh);
            } else {
                var cm = new ColorMatrix { Matrix33 = opacity };
                using (var ia = new ImageAttributes()) {
                    ia.SetColorMatrix(cm, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                    g.DrawImage(img, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(dw), (int)Math.Round(dh)),
                                0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                }
            }
        }
    }

    static void DrawBrandIcon(Graphics g, string pngPath, float cx, float cy, float targetH, float opacity) {
        using (var img = new Bitmap(pngPath)) {
            float sc = targetH / img.Height;
            float dw = img.Width * sc, dh = targetH;
            float dx = cx - dw * 0.5f, dy = cy - dh * 0.5f;
            if (opacity >= 0.999f) {
                g.DrawImage(img, dx, dy, dw, dh);
            } else {
                var cm = new ColorMatrix { Matrix33 = opacity };
                using (var ia = new ImageAttributes()) {
                    ia.SetColorMatrix(cm, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                    g.DrawImage(img, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(dw), (int)Math.Round(dh)),
                                0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                }
            }
        }
    }

    static void DrawSubtleLattice(Graphics g, int W, int H, int stepX, int stepY, Color lineCol) {
        using (var p = new Pen(lineCol, 1f)) {
            for (int y = 0; y <= H; y += stepY) g.DrawLine(p, 0, y, W, y);
            for (int x = -H; x <= W + H; x += stepX) {
                g.DrawLine(p, x, 0, x + H * 0.58f, H);
                g.DrawLine(p, x, H, x + H * 0.58f, 0);
            }
        }
    }

    // 1A) Authentic Minimalist Football Club Career Press Studio Backdrop Wall
    public static void BuildPressWall(string brandDir, string outPng, int size, bool transferLayout, string accentHex) {
        using (var bmp = new Bitmap(size, size, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            Color bg      = Color.FromArgb(255, 16, 19, 24);
            Color eaGreen = ParseHex(accentHex);

            g.Clear(bg);
            DrawSubtleLattice(g, size, size, Math.Max(24, size / 16), Math.Max(20, size / 20), Color.FromArgb(18, 255, 255, 255));

            string lkpGW = Path.Combine(brandDir, "lockup_green_white.png");
            string lkpW  = Path.Combine(brandDir, "lockup_white.png");

            // Clean understated step-and-repeat sponsor media wall using authentic logo_football_club_transparent.png (White & Green!)
            int cols = transferLayout ? 2 : 3;
            int rows = transferLayout ? 3 : 6;
            float cw = (float)size / cols;
            float ch = (float)(transferLayout ? size * 0.68f : size) / rows;
            for (int r = 0; r < rows; r++) {
                float xShift = (r % 2 == 1) ? cw * 0.5f : 0f;
                for (int c = -1; c <= cols; c++) {
                    float bx = c * cw + xShift + cw * 0.12f;
                    float by = r * ch + ch * 0.24f;
                    float bw = cw * 0.76f;
                    float bh = ch * 0.52f;
                    if (bx + bw < 0 || bx > size) continue;
                    string useLogo = ((r + c) % 2 == 0) ? lkpGW : lkpW;
                    DrawBrandFit(g, useLogo, bx, by, bw, bh, 0.96f);
                }
            }

            if (transferLayout && size == 256) {
                using (var br1 = new SolidBrush(Color.FromArgb(255, 245, 248, 252))) g.FillRectangle(br1, 102, 184, 62, 64);
                using (var br2 = new SolidBrush(Color.FromArgb(255, 18, 22, 28)))   g.FillRectangle(br2, 178, 184, 64, 64);
                using (var brG = new SolidBrush(eaGreen))                           g.FillRectangle(brG, 178, 184, 64, 3);
            }

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 1B) Harmonize studio bokeh glass (removes muddy brown -> clean cool neutral stadium night)
    public static void HarmonizeStudioBokeh(Bitmap orig, string outPng, bool keepGoldSpotlights) {
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    float b = px[i], g = px[i+1], r = px[i+2];
                    float lum = 0.299f * r + 0.587f * g + 0.114f * b;
                    if (keepGoldSpotlights) {
                        if (lum > 205f) {
                            px[i+2] = Clamp(lum); px[i+1] = Clamp(lum); px[i] = Clamp(lum);
                        } else {
                            float t = lum / 205f;
                            px[i+2] = Clamp(12 + t * 52);
                            px[i+1] = Clamp(16 + t * 62);
                            px[i]   = Clamp(20 + t * 58);
                        }
                    } else {
                        if (y > H * 0.74f && lum > 235f) continue;
                        if (lum > 225f) {
                            px[i+2] = Clamp(lum); px[i+1] = Clamp(lum); px[i] = Clamp(lum);
                        } else {
                            px[i+2] = Clamp(lum * 0.52f + 6);
                            px[i+1] = Clamp(lum * 0.56f + 8);
                            px[i]   = Clamp(lum * 0.60f + 10);
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 2A) Winners Podium (512x512): Refined matte charcoal velvet carpet + brushed gunmetal rails (tasteful, zero loud neon!)
    public static void BuildWinnersPlatform(string outPng) {
        const int W = 512, H = 512;
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            using (var br1 = new LinearGradientBrush(new Rectangle(0, 0, W, 128),
                Color.FromArgb(255, 58, 64, 72), Color.FromArgb(255, 24, 28, 34), 90f)) g.FillRectangle(br1, 0, 0, W, 128);
            using (var pRail = new Pen(Color.FromArgb(200, 210, 218, 226), 2f)) {
                g.DrawLine(pRail, 0, 62, W, 62);
                g.DrawLine(pRail, 0, 96, W, 96);
            }

            // Matte dark charcoal velvet carpet (replaces old Konami blue carpet)
            using (var br2 = new SolidBrush(Color.FromArgb(255, 18, 21, 26))) g.FillRectangle(br2, 0, 128, W, 128);
            var rng = new Random(2026);
            for (int i = 0; i < 16000; i++) {
                int rx = rng.Next(0, W), ry = rng.Next(128, 256), v = rng.Next(14, 30);
                bmp.SetPixel(rx, ry, Color.FromArgb(255, v, v + 2, v + 4));
            }
            using (var brSilver = new SolidBrush(Color.FromArgb(200, 220, 226, 232))) {
                g.FillRectangle(brSilver, 0, 128, W, 2);
                g.FillRectangle(brSilver, 0, 254, W, 2);
            }

            // Dark architectural slate floor tiles
            using (var br3 = new SolidBrush(Color.FromArgb(255, 30, 34, 40))) g.FillRectangle(br3, 0, 256, W, 256);
            using (var pGrid = new Pen(Color.FromArgb(95, 62, 68, 78), 1.2f)) {
                for (int x = 0; x <= W; x += 16) g.DrawLine(pGrid, x, 256, x, 512);
                for (int y = 256; y <= H; y += 16) g.DrawLine(pGrid, 0, y, W, y);
            }
            using (var brCorner = new SolidBrush(Color.FromArgb(255, 38, 43, 50))) g.FillRectangle(brCorner, 0, 256, 32, 64);

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 2B) Cup Stand (256x256): Brushed Matte Charcoal Plinth + Crisp Theme Triangle Crest Plaque
    public static void BuildCupstand(string brandDir, string outPng, string accentHex) {
        const int W = 256, H = 256;
        Color acc = ParseHex(accentHex);
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, W, H),
                Color.FromArgb(255, 36, 40, 46), Color.FromArgb(255, 18, 21, 26), 90f)) g.FillRectangle(br, 0, 0, W, H);
            using (var pGroove = new Pen(Color.FromArgb(210, 212, 220, 228), 2f)) g.DrawLine(pGroove, 0, 62, W, 62);

            Rectangle rq = new Rectangle(128, 128, 128, 128);
            using (var brBevel = new LinearGradientBrush(rq, Color.FromArgb(255, 88, 96, 106), Color.FromArgb(255, 24, 28, 34), 45f)) g.FillRectangle(brBevel, rq);
            using (var brIn = new SolidBrush(Color.FromArgb(255, 14, 17, 22))) g.FillRectangle(brIn, 140, 140, 104, 104);
            using (var brG = new SolidBrush(acc)) g.FillRectangle(brG, 140, 140, 104, 3);
            DrawBrandIcon(g, Path.Combine(brandDir, "icon_green.png"), 192f, 195f, 60f, 1.0f);

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 2C) MVP Ceremony Boards (512x512): Gold continent silhouette on deep matte charcoal + clean white/theme hairline
    public static void BuildMvpBoard(Bitmap orig, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    float b = px[i], g = px[i+1], r = px[i+2];
                    if (y < 302) {
                        if ((r - b) > 16f && r > 125f) {
                            px[i+2] = Clamp(r * 1.04f); px[i+1] = Clamp(g * 1.02f); px[i] = Clamp(b * 0.92f);
                        } else {
                            px[i+2] = 14; px[i+1] = 17; px[i] = 22;
                        }
                    } else if (y < 318) {
                        if (y < 306) { px[i+2] = acc.R; px[i+1] = acc.G; px[i] = acc.B; }
                        else { px[i+2] = 236; px[i+1] = 240; px[i] = 244; }
                    } else {
                        int band = (y - 318) / 65;
                        byte v = (byte)((band == 0) ? 16 : (band == 1) ? 24 : 19);
                        px[i+2] = v; px[i+1] = (byte)(v + 2); px[i] = (byte)(v + 5);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 3) 4th Official Electronic Sub Board
    public static void RemapSubBoardDigits(Bitmap orig, string outPng, bool isInGreen) {
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                float b = px[i], g = px[i+1], r = px[i+2];
                float intensity = Math.Max(r, Math.Max(g, b));
                float sat = intensity - Math.Min(r, Math.Min(g, b));
                if (sat > 26f && intensity > 70f) {
                    float k = Math.Min(1f, (intensity - 50f) / 185f);
                    if (isInGreen) { px[i+2] = Clamp(20*k); px[i+1] = Clamp(235*k); px[i] = Clamp(108*k); }
                    else           { px[i+2] = Clamp(244*k); px[i+1] = Clamp(42*k); px[i] = Clamp(58*k); }
                } else {
                    float d = intensity * 0.45f;
                    px[i+2] = Clamp(d*0.6f+6); px[i+1] = Clamp(d*0.65f+8); px[i] = Clamp(d*0.7f+10);
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    public static void BuildJudgeBoardFrame(Bitmap orig, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        using (orig)
        using (var g = HQ(orig)) {
            using (var brG = new SolidBrush(acc)) g.FillRectangle(brG, 105, 0, 22, 2);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 4A) ball018_c.dds (PES 2017 Default Ball -> Realistic Pearl White + Matte Carbon Black + Theme Accent + Triangle Mark!)
    public static void BuildBall018(Bitmap orig, string brandDir, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                float b = px[i], g = px[i+1], r = px[i+2];
                float mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
                float sat = mx - mn, lum = 0.299f * r + 0.587f * g + 0.114f * b;

                if (sat < 14f && lum > 155f && lum < 210f) {
                    px[i+2] = 240; px[i+1] = 243; px[i] = 246;
                } else if (r > b + 16f && g > b + 6f) {
                    float k = Math.Min(1f, (r - 20f) / 215f);
                    px[i+2] = Clamp(acc.R * (0.25f + 0.70f * k));
                    px[i+1] = Clamp(acc.G * (0.25f + 0.70f * k));
                    px[i]   = Clamp(acc.B * (0.25f + 0.70f * k));
                } else {
                    px[i+2] = Clamp(lum * 0.78f + 6);
                    px[i+1] = Clamp(lum * 0.80f + 7);
                    px[i]   = Clamp(lum * 0.84f + 9);
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                PointF[] tTop = new PointF[] { new PointF(12, 312), new PointF(79, 349), new PointF(12, 386) };
                PointF[] tBot = new PointF[] { new PointF(12, 424), new PointF(79, 461), new PointF(12, 498) };
                using (var brG = new SolidBrush(acc)) {
                    g.FillPolygon(brG, tTop); g.FillPolygon(brG, tBot);
                }
                string icoK = Path.Combine(brandDir, "icon_black.png");
                DrawBrandIcon(g, icoK, 33f, 349f, 24f, 1.0f);
                DrawBrandIcon(g, icoK, 33f, 461f, 24f, 1.0f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 4B) ball000_c.dds (Classic 32-Panel Ball -> Clean Realistic Pearl White + Matte Black Leather + Crisp Pure White Triangle Mark!)
    public static void BuildBall000(Bitmap orig, string brandDir, string outPng) {
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    float lum = 0.299f * px[i+2] + 0.587f * px[i+1] + 0.114f * px[i];
                    if (y < 264 && x < (318f - y * 0.41f)) {
                        px[i+2] = Clamp(lum * 0.48f + 8);
                        px[i+1] = Clamp(lum * 0.50f + 9);
                        px[i]   = Clamp(lum * 0.54f + 11);
                    } else if (lum > 175f) {
                        px[i+2] = Clamp(lum * 1.06f + 10);
                        px[i+1] = Clamp(lum * 1.07f + 10);
                        px[i]   = Clamp(lum * 1.07f + 10);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_white.png"), 128f, 142f, 46f, 0.92f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 4C) ball016_c.dds (Generic Modern Ball -> Crisp Pearl White + Matte Black + Theme Accent & Pure White Triangle Marks)
    public static void BuildBall016(Bitmap orig, string brandDir, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                float b = px[i], g = px[i+1], r = px[i+2];
                float sat = Math.Max(r, Math.Max(g, b)) - Math.Min(r, Math.Min(g, b));
                float lum = 0.299f * r + 0.587f * g + 0.114f * b;
                if (sat < 14f && lum > 175f) {
                    px[i+2] = 242; px[i+1] = 245; px[i] = 248;
                } else if (r > b + 25f) {
                    px[i+2] = 16; px[i+1] = 20; px[i] = 24;
                } else if (b > r + 15f) {
                    if (lum < 120f) { px[i+2] = Clamp(acc.R * 0.86f); px[i+1] = Clamp(acc.G * 0.86f); px[i] = Clamp(acc.B * 0.86f); }
                    else            { px[i+2] = 36; px[i+1] = 44;  px[i] = 52; }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                using (var brO = new SolidBrush(Color.FromArgb(255, 14, 17, 22))) {
                    g.FillEllipse(brO, 216, 166, 80, 80);
                    g.FillRectangle(brO, 232, 448, 48, 36);
                }
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_green.png"), 256f, 208f, 50f, 1.0f);
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_white.png"), 256f, 466f, 24f, 1.0f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot  = Split-Path -Parent $PSScriptRoot
$theme    = Get-ModThemeConfig -ModRoot $modRoot
$accHex   = $theme.colors.accentPrimary
$bRoot    = Join-Path $modRoot 'workspace\vanilla_backup\matchday_overhaul'
$liveDir  = Join-Path $modRoot 'workspace\staging'
$outDir   = Join-Path ([IO.Path]::GetTempPath()) ("pes2017_pkgD_" + [Guid]::NewGuid().ToString('N').Substring(0,8))
$brandDir = Join-Path $modRoot 'assets\brand_flat'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'fc_brand_logo.ps1')
if ($LASTEXITCODE -ne 0) { throw "fc_brand_logo.ps1 failed" }

Write-Host "Building Authentic Football Club Package D (3D Rooms, Podium, Sub Board & Match Balls; theme=$($theme.preset))..." -ForegroundColor Cyan

$compiled = 0
function Compile-PkgD([string]$rel, [string]$pngPath) {
    $orig = Join-Path $bRoot $rel
    if (!(Test-Path $orig)) { throw "Missing vanilla backup: $orig" }
    $dest = Join-Path $liveDir $rel
    [Pes2017DdsCompiler]::CompileFromOriginal($orig, $pngPath, $dest)
    $script:compiled++
}

try {
    $pngPress1024 = Join-Path $outDir 'press_wall_fc_1024.png'
    $pngPress128  = Join-Path $outDir 'press_wall_fc_128.png'
    $pngTransfer  = Join-Path $outDir 'transfer_room_fc_256.png'
    [Fc3dPkgD]::BuildPressWall($brandDir, $pngPress1024, 1024, $false, $accHex)
    [Fc3dPkgD]::BuildPressWall($brandDir, $pngPress128, 128, $false, $accHex)
    [Fc3dPkgD]::BuildPressWall($brandDir, $pngTransfer, 256, $true, $accHex)

    foreach ($rel in @(
        'common\demo\fixdemoobj\news_bg_sp_derby\news_bg_sp_derby_g3.dds',
        'common\demo\fixdemoobj\news_bg_sp_derby\news_bg_sp_standup_g3.dds',
        'common\demo\fixdemoobj\news_bg_sp_derby_01\news_bg_sp_derby_01_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_sp_derby_02\news_bg_sp_derby_02_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_sp_derby_03\news_bg_sp_derby_03_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_sp_standup\news_bg_sp_standup_g3.dds'
    )) { Compile-PkgD $rel $pngPress1024 }
    Compile-PkgD 'common\demo\fixdemoobj\news_bg_sp_standup\news_bg_sp_standup_bsm_g3.dds' $pngPress128
    Compile-PkgD 'common\demo\fixdemoobj\item_bg_transfer\item_bg_transfer_bsm.dds' $pngTransfer
    Compile-PkgD 'common\demo\fixdemoobj\item_bg_transfer_02\item_bg_transfer_02_bsm.dds' $pngTransfer

    foreach ($rel in @(
        'common\demo\fixdemoobj\news_bg_cmn_df_001\news_bg_cmn_df_001_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_002\news_bg_cmn_df_002_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_003\news_bg_cmn_df_003_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_004\news_bg_cmn_df_004_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_dfs_001\news_bg_cmn_dfs_001_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_dfs_002\news_bg_cmn_dfs_002_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_dfs_003\news_bg_cmn_dfs_003_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_f_001\news_bg_cmn_df_f_001_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_f_002\news_bg_cmn_df_f_002_bsm_g3.dds',
        'common\demo\fixdemoobj\news_bg_cmn_df_s_001\news_bg_cmn_df_s_001_bsm_g3.dds'
    )) {
        $tmp = Join-Path $outDir (([IO.Path]::GetFileNameWithoutExtension($rel)) + '_fc.png')
        [Fc3dPkgD]::HarmonizeStudioBokeh([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot $rel)), $tmp, $false)
        Compile-PkgD $rel $tmp
    }
    $pngHonor = Join-Path $outDir 'item_bg_honor_fc.png'
    [Fc3dPkgD]::HarmonizeStudioBokeh([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot 'common\demo\fixdemoobj\item_bg_honor\item_bg_honor_bsm.dds')), $pngHonor, $true)
    Compile-PkgD 'common\demo\fixdemoobj\item_bg_honor\item_bg_honor_bsm.dds' $pngHonor

    $pngPodium = Join-Path $outDir 'winners_platform_fc.png'
    $pngCup    = Join-Path $outDir 'cupstand_cmn_fc.png'
    [Fc3dPkgD]::BuildWinnersPlatform($pngPodium)
    [Fc3dPkgD]::BuildCupstand($brandDir, $pngCup, $accHex)
    Compile-PkgD 'common\demo\fixdemoobj\winners_platform_common\platform_common_clm.dds' $pngPodium
    Compile-PkgD 'common\demo\fixdemoobj\cupstand_cmn\stand_common_clm.dds' $pngCup

    foreach ($mvp in @('board_mvp_world_hi', 'board_mvp_asia_hi', 'board_mvp_south_hi')) {
        $rel = "common\demo\fixdemoobj\$mvp\$($mvp)_bsm_g3.dds"
        $pngMvp = Join-Path $outDir "$($mvp)_fc.png"
        [Fc3dPkgD]::BuildMvpBoard([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot $rel)), $pngMvp, $accHex)
        Compile-PkgD $rel $pngMvp
    }

    $pngJFrame = Join-Path $outDir 'judgeFlagBoard_frame_fc.png'
    [Fc3dPkgD]::BuildJudgeBoardFrame([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot 'common\demo\prop\judgeFlagBoard\judgeFlagBoard_clm.dds')), $pngJFrame, $accHex)
    Compile-PkgD 'common\demo\prop\judgeFlagBoard\judgeFlagBoard_clm.dds' $pngJFrame

    foreach ($sub in @(
        @{ f='board_in01.dds';  in=$true  },
        @{ f='board_in10.dds';  in=$true  },
        @{ f='board_out01.dds'; in=$false },
        @{ f='board_out10.dds'; in=$false }
    )) {
        $rel = "common\demo\prop\judgeFlagBoard\$($sub.f)"
        $pngS = Join-Path $outDir (([IO.Path]::GetFileNameWithoutExtension($sub.f)) + '_fc.png')
        [Fc3dPkgD]::RemapSubBoardDigits([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot $rel)), $pngS, $sub.in)
        Compile-PkgD $rel $pngS
    }

    $pngB18 = Join-Path $outDir 'ball018_fc.png'
    $pngB00 = Join-Path $outDir 'ball000_fc.png'
    $pngB16 = Join-Path $outDir 'ball016_fc.png'
    [Fc3dPkgD]::BuildBall018([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot 'common\render\model\ball\ball018\ball018_c.dds')), $brandDir, $pngB18, $accHex)
    [Fc3dPkgD]::BuildBall000([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot 'common\render\model\ball\ball000\ball000_c.dds')), $brandDir, $pngB00)
    [Fc3dPkgD]::BuildBall016([Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot 'common\render\model\ball\ball016\ball016_c.dds')), $brandDir, $pngB16, $accHex)
    Compile-PkgD 'common\render\model\ball\ball018\ball018_c.dds' $pngB18
    Compile-PkgD 'common\render\model\ball\ball000\ball000_c.dds' $pngB00
    Compile-PkgD 'common\render\model\ball\ball016\ball016_c.dds' $pngB16
} finally {
    if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
}

Write-Host "Authentic Football Club Package D complete: $compiled 3D DDS compiled!" -ForegroundColor Green
