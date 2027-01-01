<#
  PES 2017 - Authentic Football Club 3D Rooms, Podium, Sub Board & Pro Match Balls (Package D)
  Clean realistic broadcast aesthetic (matte charcoal architectural triangle lattice + subtle white/silver FOOTBALL CLUB branding + realistic physical materials, zero cheesy glowing laser lines):
    1. Press Conference & Transfer Studios (dt12): Matte charcoal + subtle geometric wireframe lattice + understated silver-white FOOTBALL CLUB media backdrop
    2. Winners Podium, Trophy Stand & MVP Boards (dt12): Matte charcoal velvet carpet, brushed gunmetal rails, minimal silver+green FC trophy plaque
    3. 4th Official Electronic Substitution Board (dt12): Clean high-contrast Green IN / Red OUT LED digits
    4. Generic Default Match Balls (dt15): Realistic Pearl White + Matte Carbon Black + refined Football Club Emerald Green (#0FD662) + FC mark (ball018, ball000, ball016)
#>
param(
    [switch]$BallsOnly
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"
. "$PSScriptRoot\dds_compiler.ps1"

if (-not ([System.Management.Automation.PSTypeName]'Fc3dPkgD').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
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

    static void DrawBrandIconRotated(Graphics g, string pngPath, float cx, float cy, float targetH, float angleDeg, float opacity) {
        using (var img = new Bitmap(pngPath)) {
            float sc = targetH / img.Height;
            float dw = img.Width * sc, dh = targetH;
            var state = g.Save();
            try {
                g.TranslateTransform(cx, cy);
                if (Math.Abs(angleDeg) > 0.01f) g.RotateTransform(angleDeg);
                if (opacity >= 0.999f) {
                    g.DrawImage(img, -dw * 0.5f, -dh * 0.5f, dw, dh);
                } else {
                    var cm = new ColorMatrix { Matrix33 = opacity };
                    using (var ia = new ImageAttributes()) {
                        ia.SetColorMatrix(cm, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                        g.DrawImage(img, new Rectangle((int)Math.Round(-dw * 0.5f), (int)Math.Round(-dh * 0.5f), (int)Math.Round(dw), (int)Math.Round(dh)),
                                    0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                    }
                }
            } finally {
                g.Restore(state);
            }
        }
    }

    static float ClampF(float v, float lo, float hi) { return v < lo ? lo : (v > hi ? hi : v); }

    // 4A) ball018_c.dds (PES 2017 Default Ball -> Sleek Pearl White + Matte Carbon Graphite Crystals + Crisp Accent Trim + Upright FC Centerpiece!)
    public static void BuildBall018(Bitmap orig, string brandDir, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        // Bright metallic highlight tint derived from theme accent
        float hiR = Math.Min(255f, acc.R * 0.72f + 92f);
        float hiG = Math.Min(255f, acc.G * 0.72f + 92f);
        float hiB = Math.Min(255f, acc.B * 0.72f + 92f);

        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);

            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    float b = px[i], g = px[i+1], r = px[i+2];
                    float mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
                    float sat = mx - mn, lum = 0.299f * r + 0.587f * g + 0.114f * b;

                    // Exact mask for ONLY the 4 bottom-left centerpiece triangles (zero overlap onto dark chevron!)
                    bool inTriZone = (x < 85 && y > 304)
                        || (x >= 88 && x <= 165 && y >= 362 && y <= 448 && (y - 360f) >= (x - 90f) * 0.52f);

                    if (sat < 14f && lum > 148f && lum < 192f) {
                        // Crisp pearl-white leather base panel
                        px[i+2] = 242; px[i+1] = 245; px[i] = 248;
                    } else if (inTriZone && (r > b + 16f || lum < 135f)) {
                        // Smooth theme-accent brushed metallic facets on the 4 centerpiece triangles
                        float k = ClampF((lum - 35f) / 185f, 0.18f, 1.0f);
                        float sheen = ClampF((lum - 165f) / 80f, 0f, 1f);
                        px[i+2] = Clamp(acc.R * (0.28f + 0.72f * k) * (1f - sheen * 0.45f) + hiR * sheen * 0.55f);
                        px[i+1] = Clamp(acc.G * (0.28f + 0.72f * k) * (1f - sheen * 0.45f) + hiG * sheen * 0.55f);
                        px[i]   = Clamp(acc.B * (0.28f + 0.72f * k) * (1f - sheen * 0.45f) + hiB * sheen * 0.55f);
                    } else {
                        // Dark carbon-graphite geometric crystal panels + smooth continuous theme-accent metallic trim on gold borders
                        float cLum = lum * 0.80f + 8f;
                        float grR = cLum * 0.96f, grG = cLum * 0.99f, grB = cLum * 1.04f;
                        float goldScore = ClampF(((r - b) - 34f) / 26f, 0f, 1f) * ClampF((lum - 104f) / 34f, 0f, 1f);
                        if (goldScore > 0.001f && !inTriZone && g > b + 12f) {
                            float k = ClampF((lum - 100f) / 120f, 0.35f, 1.0f);
                            float trR = acc.R * (0.55f + 0.35f * k) + 38f * k;
                            float trG = acc.G * (0.55f + 0.35f * k) + 38f * k;
                            float trB = acc.B * (0.55f + 0.35f * k) + 38f * k;
                            px[i+2] = Clamp(grR * (1f - goldScore) + trR * goldScore);
                            px[i+1] = Clamp(grG * (1f - goldScore) + trG * goldScore);
                            px[i]   = Clamp(grB * (1f - goldScore) + trB * goldScore);
                        } else {
                            px[i+2] = Clamp(grR);
                            px[i+1] = Clamp(grG);
                            px[i]   = Clamp(grB);
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                // Clean brushed-metallic theme triangles over topL & botL (wipes Konami "CONTROL REALITY" / "PES 1995" text completely)
                PointF[] tTop = new PointF[] { new PointF(11, 310), new PointF(80, 349), new PointF(11, 388) };
                PointF[] tBot = new PointF[] { new PointF(11, 422), new PointF(80, 461), new PointF(11, 500) };

                Color accDark = Color.FromArgb(255, Clamp(acc.R * 0.56f), Clamp(acc.G * 0.56f), Clamp(acc.B * 0.56f));
                Color accLite = Color.FromArgb(255, Clamp(hiR), Clamp(hiG), Clamp(hiB));

                foreach (var tri in new PointF[][] { tTop, tBot }) {
                    float minY = tri[0].Y, maxY = tri[2].Y, midY = tri[1].Y;
                    using (var br = new LinearGradientBrush(new PointF(11, minY), new PointF(80, maxY), accLite, accDark)) {
                        g.FillPolygon(br, tri);
                    }
                    // Subtle top-half geometric facet sheen
                    PointF[] upperHalf = new PointF[] { tri[0], tri[1], new PointF(11, midY) };
                    using (var brFacet = new SolidBrush(Color.FromArgb(34, 255, 255, 255))) {
                        g.FillPolygon(brFacet, upperHalf);
                    }
                    using (var pEdge = new Pen(Color.FromArgb(145, 16, 20, 26), 1.4f)) {
                        g.DrawPolygon(pEdge, tri);
                    }
                }

                // Rotate -90 deg so the inverted FC triangle sits 100% UPRIGHT & CONCENTRIC on the 3D ball!
                string icoK = Path.Combine(brandDir, "icon_black.png");
                DrawBrandIconRotated(g, icoK, 35f, 349f, 27f, -90f, 0.96f);
                DrawBrandIconRotated(g, icoK, 35f, 461f, 27f, -90f, 0.96f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 4B) ball000_c.dds (Classic 32-Panel Ball -> Clean Realistic Pearl White + Matte Black Leather + Subtle Centered White FC Mark!)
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
                        // Rich matte black leather pentagon preserving authentic subtle leather shading
                        px[i+2] = Clamp(lum * 0.45f + 9f);
                        px[i+1] = Clamp(lum * 0.47f + 10f);
                        px[i]   = Clamp(lum * 0.50f + 11f);
                    } else if (lum > 170f) {
                        // Crisp pearl-white leather hexagons preserving stitched seam borders
                        px[i+2] = Clamp(lum * 1.07f + 10f);
                        px[i+1] = Clamp(lum * 1.08f + 10f);
                        px[i]   = Clamp(lum * 1.08f + 10f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                // Exact 3D front pentagon UV centroid measured from ball000/ball.model: (128.8, 138.8)
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_white.png"), 128.8f, 138.8f, 40f, 0.86f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // 4C) ball016_c.dds (Modern Pro Ball -> Crisp Pearl White + Matte Obsidian Core + Zero-Purple Theme Accent Mosaic + Sleek FC Shield!)
    public static void BuildBall016(Bitmap orig, string brandDir, string outPng, string accentHex) {
        Color acc = ParseHex(accentHex);
        using (orig) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                float b = px[i], g = px[i+1], r = px[i+2];
                float mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
                float sat = mx - mn;
                float lum = 0.299f * r + 0.587f * g + 0.114f * b;

                if (sat < 16f && lum > 168f) {
                    // Clean pearl-white panel base
                    px[i+2] = 243; px[i+1] = 246; px[i] = 249;
                } else if (sat < 16f) {
                    // Valve dot or neutral dark detail
                    px[i+2] = Clamp(lum * 0.85f); px[i+1] = Clamp(lum * 0.87f); px[i] = Clamp(lum * 0.90f);
                } else if (r > g + 24f && r >= b - 12f) {
                    // Red/crimson inner burst -> sleek deep matte obsidian/charcoal preserving mosaic block contrast
                    float k = ClampF((lum - 30f) / 140f, 0f, 1f);
                    px[i+2] = Clamp(16f + 28f * k);
                    px[i+1] = Clamp(20f + 32f * k);
                    px[i]   = Clamp(25f + 36f * k);
                } else {
                    // ALL blue/violet/purple/cyan outer burst tiles -> clean theme accent & cool slate-silver gradient (0 purple survives!)
                    if (lum < 128f) {
                        float k = ClampF((lum - 25f) / 105f, 0.30f, 1.0f);
                        px[i+2] = Clamp(acc.R * (0.45f + 0.55f * k));
                        px[i+1] = Clamp(acc.G * (0.45f + 0.55f * k));
                        px[i]   = Clamp(acc.B * (0.45f + 0.55f * k));
                    } else {
                        // Outer fading pale-blue mosaic tiles -> subtle cool silver-tinted accent fading smoothly into white!
                        float t = ClampF((lum - 128f) / 95f, 0f, 1f);
                        px[i+2] = Clamp(acc.R * (1f - t * 0.72f) + 218f * (t * 0.72f));
                        px[i+1] = Clamp(acc.G * (1f - t * 0.72f) + 224f * (t * 0.72f));
                        px[i]   = Clamp(acc.B * (1f - t * 0.72f) + 230f * (t * 0.72f));
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);

            using (var g = HQ(orig)) {
                // Sleek chamfered hexagonal shield matching ball016's 3-arm Y silhouette (wipes old PES/KONAMI red center cleanly)
                PointF[] shield = new PointF[] {
                    new PointF(214, 174), new PointF(298, 174),
                    new PointF(312, 200), new PointF(268, 266),
                    new PointF(244, 266), new PointF(200, 200)
                };
                using (var brO = new SolidBrush(Color.FromArgb(255, 16, 20, 26))) g.FillPolygon(brO, shield);
                using (var pAcc = new Pen(acc, 2.2f)) g.DrawPolygon(pAcc, shield);
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_green.png"), 256f, 214f, 46f, 1.0f);

                // Cleanly wipe old bottom blue "THE PITCH IS OURS" badge into pearl white + crisp mini black FC emblem
                using (var brW = new SolidBrush(Color.FromArgb(255, 243, 246, 249))) {
                    g.FillRectangle(brW, 224, 444, 64, 48);
                }
                DrawBrandIcon(g, Path.Combine(brandDir, "icon_black.png"), 256f, 466f, 20f, 0.90f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    static float Edge2D(float ax, float ay, float bx, float by, float px, float py) {
        return (px - ax) * (by - ay) - (py - ay) * (bx - ax);
    }

    // 4D) Authentic Fox Engine (PES 2017) 3D ball.model 2x-SSAA Software Rasterizer!
    //     Renders the EXACT in-game 3D ball UV mesh to 256x256 RGBA PNG (matching Konami's official ball thumbnails 1:1).
    public static void BuildBallMeshThumbnail(string texturePngPath, string ballModelPath, string ballId, string outThumbPng) {
        if (string.IsNullOrEmpty(ballModelPath) || !File.Exists(ballModelPath)) {
            BuildBallSphereThumbnail(texturePngPath, outThumbPng);
            return;
        }
        try {
            byte[] raw = File.ReadAllBytes(ballModelPath);
            if (raw.Length > 18 && raw[3] == (byte)'W' && raw[4] == (byte)'E' && raw[5] == (byte)'S' && raw[6] == (byte)'Y' && raw[7] == (byte)'S') {
                using (var msIn = new MemoryStream(raw, 18, raw.Length - 18))
                using (var ds = new DeflateStream(msIn, CompressionMode.Decompress))
                using (var msOut = new MemoryStream()) {
                    ds.CopyTo(msOut);
                    raw = msOut.ToArray();
                }
            }

            const int baseOff = 0x70;
            if (raw.Length < 0x1A4) { BuildBallSphereThumbnail(texturePngPath, outThumbPng); return; }

            int posRel = BitConverter.ToInt32(raw, 0x108); int posTyp = BitConverter.ToInt32(raw, 0x10C); int vCount = BitConverter.ToInt32(raw, 0x114);
            int nrmRel = BitConverter.ToInt32(raw, 0x11C); int nrmTyp = BitConverter.ToInt32(raw, 0x120);
            int uv0Rel = BitConverter.ToInt32(raw, 0x158); int uv0Typ = BitConverter.ToInt32(raw, 0x15C);
            int idxRel = BitConverter.ToInt32(raw, 0x18C); int idxTyp = BitConverter.ToInt32(raw, 0x190); int iCount = BitConverter.ToInt32(raw, 0x198);

            if (posTyp != 2 || uv0Typ != 7 || idxTyp != 1 || vCount <= 0 || iCount < 3) {
                BuildBallSphereThumbnail(texturePngPath, outThumbPng);
                return;
            }

            int posAbs = baseOff + posRel, nrmAbs = (nrmTyp == 3) ? (baseOff + nrmRel) : -1;
            int uv0Abs = baseOff + uv0Rel, idxAbs = baseOff + idxRel;

            float[] mPos = new float[vCount * 3];
            float[] mNrm = new float[vCount * 3];
            float[] mUv0 = new float[vCount * 2];
            ushort[] mIdx = new ushort[iCount];
            float maxR = 0.0001f;

            for (int i = 0; i < vCount; i++) {
                float x = BitConverter.ToSingle(raw, posAbs + i * 12);
                float y = BitConverter.ToSingle(raw, posAbs + i * 12 + 4);
                float z = BitConverter.ToSingle(raw, posAbs + i * 12 + 8);
                mPos[i * 3] = x; mPos[i * 3 + 1] = y; mPos[i * 3 + 2] = z;
                float r = (float)Math.Sqrt(x * x + y * y + z * z);
                if (r > maxR) maxR = r;
                if (nrmAbs >= 0) {
                    mNrm[i * 3]     = BitConverter.ToSingle(raw, nrmAbs + i * 12);
                    mNrm[i * 3 + 1] = BitConverter.ToSingle(raw, nrmAbs + i * 12 + 4);
                    mNrm[i * 3 + 2] = BitConverter.ToSingle(raw, nrmAbs + i * 12 + 8);
                } else {
                    float inv = r > 1e-6f ? 1f / r : 1f;
                    mNrm[i * 3] = x * inv; mNrm[i * 3 + 1] = y * inv; mNrm[i * 3 + 2] = z * inv;
                }
                mUv0[i * 2]     = BitConverter.ToSingle(raw, uv0Abs + i * 8);
                mUv0[i * 2 + 1] = BitConverter.ToSingle(raw, uv0Abs + i * 8 + 4);
            }
            for (int i = 0; i < iCount; i++) mIdx[i] = BitConverter.ToUInt16(raw, idxAbs + i * 2);

            const int S = 256;
            const int SS = 512;
            using (var srcRaw = new Bitmap(texturePngPath))
            using (var src = new Bitmap(srcRaw.Width, srcRaw.Height, PixelFormat.Format32bppArgb)) {
                using (var gs = Graphics.FromImage(src)) { gs.DrawImage(srcRaw, 0, 0, src.Width, src.Height); }
                int tw = src.Width, th = src.Height;
                var sbd = src.LockBits(new Rectangle(0, 0, tw, th), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                byte[] tPx = new byte[tw * th * 4];
                Marshal.Copy(sbd.Scan0, tPx, 0, tPx.Length);
                src.UnlockBits(sbd);

                float pitchDeg = 0f;
                if (string.Equals(ballId, "ball016", StringComparison.OrdinalIgnoreCase)) pitchDeg = 9f;
                else if (string.Equals(ballId, "ball018", StringComparison.OrdinalIgnoreCase)) pitchDeg = 3.5f;
                float pitch = (float)(pitchDeg * Math.PI / 180.0);
                float cosP = (float)Math.Cos(pitch), sinP = (float)Math.Sin(pitch);

                float invR = 1f / maxR;
                const float camDist = 6.0f;
                float half = SS * 0.5f;
                float projScale = (SS * 0.442f) * (float)Math.Sqrt(camDist * camDist - 1.0);

                float[] vx = new float[vCount], vy = new float[vCount], vz = new float[vCount], invW = new float[vCount];
                float[] rnx = new float[vCount], rny = new float[vCount], rnz = new float[vCount];
                for (int i = 0; i < vCount; i++) {
                    float px0 = mPos[i * 3] * invR, py0 = mPos[i * 3 + 1] * invR, pz0 = mPos[i * 3 + 2] * invR;
                    float y2 = py0 * cosP - pz0 * sinP;
                    float z2 = py0 * sinP + pz0 * cosP;
                    float iw = 1f / (camDist - z2);
                    vx[i] = half + px0 * iw * projScale;
                    vy[i] = half - y2 * iw * projScale;
                    vz[i] = z2; invW[i] = iw;

                    float nx0 = mNrm[i * 3], ny0 = mNrm[i * 3 + 1], nz0 = mNrm[i * 3 + 2];
                    float ny2 = ny0 * cosP - nz0 * sinP;
                    float nz2 = ny0 * sinP + nz0 * cosP;
                    float nl = (float)Math.Sqrt(nx0 * nx0 + ny2 * ny2 + nz2 * nz2);
                    if (nl > 1e-6f) { nx0 /= nl; ny2 /= nl; nz2 /= nl; }
                    rnx[i] = nx0; rny[i] = ny2; rnz[i] = nz2;
                }

                byte[] ssBuf = new byte[SS * SS * 4];
                float[] zBuf = new float[SS * SS];
                for (int k = 0; k < zBuf.Length; k++) zBuf[k] = float.NegativeInfinity;

                float lx = -0.36f, ly = 0.44f, lz = 0.82f;
                float ll = (float)Math.Sqrt(lx*lx + ly*ly + lz*lz);
                lx /= ll; ly /= ll; lz /= ll;
                float hx = lx, hy = ly, hz = lz + 1f;
                float hl = (float)Math.Sqrt(hx*hx + hy*hy + hz*hz);
                hx /= hl; hy /= hl; hz /= hl;

                for (int t = 0; t + 2 < iCount; t += 3) {
                    int i0 = mIdx[t], i1 = mIdx[t + 1], i2 = mIdx[t + 2];
                    if (i0 >= vCount || i1 >= vCount || i2 >= vCount) continue;
                    if (vz[i0] < -0.25f && vz[i1] < -0.25f && vz[i2] < -0.25f) continue;

                    float x0 = vx[i0], y0 = vy[i0], x1 = vx[i1], y1 = vy[i1], x2 = vx[i2], y2 = vy[i2];
                    float area = Edge2D(x0, y0, x1, y1, x2, y2);
                    if (Math.Abs(area) < 1e-4f) continue;
                    if (area < 0f) {
                        int ti = i1; i1 = i2; i2 = ti;
                        float tx = x1; x1 = x2; x2 = tx;
                        float ty = y1; y1 = y2; y2 = ty;
                        area = -area;
                    }
                    if ((rnz[i0] + rnz[i1] + rnz[i2]) < -0.35f) continue;

                    int minX = Math.Max(0, (int)Math.Floor(Math.Min(x0, Math.Min(x1, x2))));
                    int maxX = Math.Min(SS - 1, (int)Math.Ceiling(Math.Max(x0, Math.Max(x1, x2))));
                    int minY = Math.Max(0, (int)Math.Floor(Math.Min(y0, Math.Min(y1, y2))));
                    int maxY = Math.Min(SS - 1, (int)Math.Ceiling(Math.Max(y0, Math.Max(y1, y2))));

                    float invArea = 1f / area;
                    float iw0 = invW[i0], iw1 = invW[i1], iw2 = invW[i2];
                    float u0p = mUv0[i0 * 2] * iw0, v0p = mUv0[i0 * 2 + 1] * iw0;
                    float u1p = mUv0[i1 * 2] * iw1, v1p = mUv0[i1 * 2 + 1] * iw1;
                    float u2p = mUv0[i2 * 2] * iw2, v2p = mUv0[i2 * 2 + 1] * iw2;
                    float nx0 = rnx[i0], ny0 = rny[i0], nz0 = rnz[i0];
                    float nx1 = rnx[i1], ny1 = rny[i1], nz1 = rnz[i1];
                    float nx2 = rnx[i2], ny2 = rny[i2], nz2 = rnz[i2];
                    float z0 = vz[i0], z1 = vz[i1], z2 = vz[i2];

                    for (int py = minY; py <= maxY; py++) {
                        float fy = py + 0.5f;
                        int rowOff = py * SS;
                        for (int px = minX; px <= maxX; px++) {
                            float fx = px + 0.5f;
                            float w0 = Edge2D(x1, y1, x2, y2, fx, fy); if (w0 < -0.001f) continue;
                            float w1 = Edge2D(x2, y2, x0, y0, fx, fy); if (w1 < -0.001f) continue;
                            float w2 = Edge2D(x0, y0, x1, y1, fx, fy); if (w2 < -0.001f) continue;
                            w0 *= invArea; w1 *= invArea; w2 *= invArea;

                            float pz = w0 * z0 + w1 * z1 + w2 * z2;
                            int zIdx = rowOff + px;
                            if (pz <= zBuf[zIdx]) continue;
                            zBuf[zIdx] = pz;

                            float denom = w0 * iw0 + w1 * iw1 + w2 * iw2;
                            float invD = denom > 1e-8f ? 1f / denom : 1f;
                            float u = ClampF((w0 * u0p + w1 * u1p + w2 * u2p) * invD, 0f, 0.9999f);
                            float v = ClampF((w0 * v0p + w1 * v1p + w2 * v2p) * invD, 0f, 0.9999f);

                            float tfx = u * (tw - 1), tfy = v * (th - 1);
                            int tx0 = (int)tfx, ty0 = (int)tfy;
                            int tx1 = Math.Min(tw - 1, tx0 + 1), ty1 = Math.Min(th - 1, ty0 + 1);
                            float wx = tfx - tx0, wy = tfy - ty0;
                            int s00 = (ty0 * tw + tx0) * 4, s10 = (ty0 * tw + tx1) * 4;
                            int s01 = (ty1 * tw + tx0) * 4, s11 = (ty1 * tw + tx1) * 4;
                            float sb = (tPx[s00]*(1-wx)+tPx[s10]*wx)*(1-wy) + (tPx[s01]*(1-wx)+tPx[s11]*wx)*wy;
                            float sg = (tPx[s00+1]*(1-wx)+tPx[s10+1]*wx)*(1-wy) + (tPx[s01+1]*(1-wx)+tPx[s11+1]*wx)*wy;
                            float sr = (tPx[s00+2]*(1-wx)+tPx[s10+2]*wx)*(1-wy) + (tPx[s01+2]*(1-wx)+tPx[s11+2]*wx)*wy;

                            float nx = w0 * nx0 + w1 * nx1 + w2 * nx2;
                            float ny = w0 * ny0 + w1 * ny1 + w2 * ny2;
                            float nz = w0 * nz0 + w1 * nz1 + w2 * nz2;
                            float nl = (float)Math.Sqrt(nx*nx + ny*ny + nz*nz);
                            if (nl > 1e-6f) { nx /= nl; ny /= nl; nz /= nl; }

                            float ndl = Math.Max(0f, nx * lx + ny * ly + nz * lz);
                            float diff = (0.44f + 0.10f * ny) + 0.58f * ndl;
                            float ndh = Math.Max(0f, nx * hx + ny * hy + nz * hz);
                            float spec = (float)Math.Pow(ndh, 34.0) * 44f;
                            float rim = (float)Math.Pow(1.0 - ClampF(nz, 0f, 1f), 3.2) * 16f;

                            int di = zIdx * 4;
                            ssBuf[di]     = Clamp(sb * diff + spec + rim);
                            ssBuf[di + 1] = Clamp(sg * diff + spec + rim);
                            ssBuf[di + 2] = Clamp(sr * diff + spec + rim);
                            ssBuf[di + 3] = 255;
                        }
                    }
                }

                byte[] outPx = new byte[S * S * 4];
                for (int y = 0; y < S; y++) {
                    for (int x = 0; x < S; x++) {
                        int aSum = 0, bSum = 0, gSum = 0, rSum = 0;
                        for (int dy = 0; dy < 2; dy++) {
                            int sRow = (y * 2 + dy) * SS;
                            for (int dx = 0; dx < 2; dx++) {
                                int si = (sRow + x * 2 + dx) * 4;
                                int a = ssBuf[si + 3];
                                if (a > 0) {
                                    bSum += ssBuf[si]; gSum += ssBuf[si + 1]; rSum += ssBuf[si + 2]; aSum += a;
                                }
                            }
                        }
                        int oi = (y * S + x) * 4;
                        if (aSum > 0) {
                            int cov = aSum / 255;
                            outPx[oi]     = (byte)(bSum / cov);
                            outPx[oi + 1] = (byte)(gSum / cov);
                            outPx[oi + 2] = (byte)(rSum / cov);
                            outPx[oi + 3] = (byte)(aSum / 4);
                        }
                    }
                }

                using (var outBmp = new Bitmap(S, S, PixelFormat.Format32bppArgb)) {
                    var obd = outBmp.LockBits(new Rectangle(0, 0, S, S), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(outPx, 0, obd.Scan0, outPx.Length);
                    outBmp.UnlockBits(obd);
                    Directory.CreateDirectory(Path.GetDirectoryName(outThumbPng));
                    outBmp.Save(outThumbPng, ImageFormat.Png);
                }
            }
        } catch {
            BuildBallSphereThumbnail(texturePngPath, outThumbPng);
        }
    }

    // Fallback spherical wrap (only used if ball.model is unavailable)
    public static void BuildBallSphereThumbnail(string texturePngPath, string outThumbPng) {
        const int S = 256;
        using (var srcRaw = new Bitmap(texturePngPath))
        using (var src = new Bitmap(srcRaw.Width, srcRaw.Height, PixelFormat.Format32bppArgb)) {
            using (var gs = Graphics.FromImage(src)) { gs.DrawImage(srcRaw, 0, 0, src.Width, src.Height); }
            int tw = src.Width, th = src.Height;
            var sbd = src.LockBits(new Rectangle(0, 0, tw, th), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] tPx = new byte[tw * th * 4];
            Marshal.Copy(sbd.Scan0, tPx, 0, tPx.Length);
            src.UnlockBits(sbd);

            byte[] outPx = new byte[S * S * 4];
            float cx = S * 0.5f, cy = S * 0.485f, rad = S * 0.425f;
            // Studio key light from top-left-front
            float lx = -0.38f, ly = -0.46f, lz = 0.80f;
            float ll = (float)Math.Sqrt(lx*lx + ly*ly + lz*lz);
            lx /= ll; ly /= ll; lz /= ll;

            for (int y = 0; y < S; y++) {
                for (int x = 0; x < S; x++) {
                    int di = (y * S + x) * 4;
                    float dx = (x + 0.5f - cx) / rad;
                    float dy = (y + 0.5f - cy) / rad;
                    float r2 = dx * dx + dy * dy;
                    if (r2 <= 1.015f) {
                        float rDist = (float)Math.Sqrt(r2);
                        float edgeA = (rDist <= 0.985f) ? 1.0f : Math.Max(0f, Math.Min(1f, (1.008f - rDist) / 0.023f));
                        float nz = (float)Math.Sqrt(Math.Max(0.0001f, 1.0f - Math.Min(1.0f, r2)));
                        float nx = dx, ny = dy;

                        // Spherical UV mapping with slight aesthetic tilt so center logo/panels face viewer cleanly
                        float u = (float)(0.5 + Math.Atan2(nx, nz) / (Math.PI * 1.65));
                        float v = (float)(0.5 + Math.Asin(Math.Max(-1f, Math.Min(1f, ny))) / Math.PI);
                        u = u - (float)Math.Floor(u);
                        v = Math.Max(0f, Math.Min(0.999f, v));

                        // Bilinear texture sample
                        float fx = u * (tw - 1), fy = v * (th - 1);
                        int x0 = (int)fx, y0 = (int)fy;
                        int x1 = Math.Min(tw - 1, x0 + 1), y1 = Math.Min(th - 1, y0 + 1);
                        float wx = fx - x0, wy = fy - y0;
                        int i00 = (y0 * tw + x0) * 4, i10 = (y0 * tw + x1) * 4;
                        int i01 = (y1 * tw + x0) * 4, i11 = (y1 * tw + x1) * 4;
                        float sb = (tPx[i00]*(1-wx)+tPx[i10]*wx)*(1-wy) + (tPx[i01]*(1-wx)+tPx[i11]*wx)*wy;
                        float sg = (tPx[i00+1]*(1-wx)+tPx[i10+1]*wx)*(1-wy) + (tPx[i01+1]*(1-wx)+tPx[i11+1]*wx)*wy;
                        float sr = (tPx[i00+2]*(1-wx)+tPx[i10+2]*wx)*(1-wy) + (tPx[i01+2]*(1-wx)+tPx[i11+2]*wx)*wy;

                        // Realistic studio sphere shading (soft ambient + diffuse + subtle rim + crisp specular!)
                        float ndl = Math.Max(0f, nx * lx + ny * ly + nz * lz);
                        float diff = 0.40f + 0.68f * ndl;
                        float hx = lx, hy = ly, hz = lz + 1.0f;
                        float hl = (float)Math.Sqrt(hx*hx + hy*hy + hz*hz);
                        float ndh = Math.Max(0f, (nx * hx + ny * hy + nz * hz) / hl);
                        float spec = (float)Math.Pow(ndh, 28.0) * 58f;
                        float rim = (float)Math.Pow(1.0f - nz, 3.0) * 18f;

                        outPx[di]     = Clamp(sb * diff + spec + rim);
                        outPx[di + 1] = Clamp(sg * diff + spec + rim);
                        outPx[di + 2] = Clamp(sr * diff + spec + rim);
                        outPx[di + 3] = Clamp(edgeA * 255f);
                    } else {
                        // Subtle soft contact shadow directly underneath the ball
                        float sdx = (x + 0.5f - cx) / (rad * 0.72f);
                        float sdy = (y + 0.5f - (cy + rad * 0.94f)) / (rad * 0.14f);
                        float sd2 = sdx * sdx + sdy * sdy;
                        if (sd2 < 1.0f) {
                            float sa = (1.0f - sd2) * (1.0f - sd2) * 125f;
                            outPx[di] = 0; outPx[di + 1] = 0; outPx[di + 2] = 0; outPx[di + 3] = Clamp(sa);
                        }
                    }
                }
            }

            using (var outBmp = new Bitmap(S, S, PixelFormat.Format32bppArgb)) {
                var obd = outBmp.LockBits(new Rectangle(0, 0, S, S), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(outPx, 0, obd.Scan0, outPx.Length);
                outBmp.UnlockBits(obd);
                Directory.CreateDirectory(Path.GetDirectoryName(outThumbPng));
                outBmp.Save(outThumbPng, ImageFormat.Png);
            }
        }
    }

    // Fit a custom user-uploaded 2D ball photo cleanly centered onto a transparent 256x256 canvas
    public static void FitCustomBallThumb(string customPhotoPng, string outThumbPng) {
        const int S = 256;
        using (var src = new Bitmap(customPhotoPng))
        using (var dst = new Bitmap(S, S, PixelFormat.Format32bppArgb))
        using (var g = HQ(dst)) {
            g.Clear(Color.Transparent);
            float pad = 16f;
            float sc = Math.Min((S - pad * 2) / src.Width, (S - pad * 2) / src.Height);
            float dw = src.Width * sc, dh = src.Height * sc;
            g.DrawImage(src, (S - dw) * 0.5f, (S - dh) * 0.5f, dw, dh);
            Directory.CreateDirectory(Path.GetDirectoryName(outThumbPng));
            dst.Save(outThumbPng, ImageFormat.Png);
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
    if (-not $BallsOnly) {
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
    }

    # Match Balls (3D on-pitch DDS + matching 2D 256x256 DXT3 menu thumbnails in common\render\thumbnail\ball\)
    # Supports user custom ball texture overrides in assets\custom_balls\ballXXX_custom.png & optional 2D thumb override ballXXX_thumb.png!
    $customBallDir = Join-Path $modRoot 'assets\custom_balls'
    $ballPreviewCache = Join-Path $modRoot 'workspace\output\ball_previews'
    New-Item -ItemType Directory -Force -Path $ballPreviewCache | Out-Null

    $ballSpecs = @(
        @{ id='ball018'; thumb='ball_018.dds'; mode='018' },
        @{ id='ball000'; thumb='ball_000.dds'; mode='000' },
        @{ id='ball016'; thumb='ball_016.dds'; mode='016' }
    )
    foreach ($bs in $ballSpecs) {
        $bid = $bs.id
        $relModel = "common\render\model\ball\$bid\$($bid)_c.dds"
        $relThumb = "common\render\thumbnail\ball\$($bs.thumb)"
        $customTex   = Join-Path $customBallDir "$($bid)_custom.png"
        $customThumb = Join-Path $customBallDir "$($bid)_thumb.png"
        $texPng      = Join-Path $outDir "$($bid)_final.png"
        $thumbPng    = Join-Path $outDir "$($bid)_thumb.png"

        if (Test-Path -LiteralPath $customTex) {
            Copy-Item -LiteralPath $customTex -Destination $texPng -Force
        } else {
            $origBmp = [Pes2017DdsCompiler]::DecodeDdsToBitmap((Join-Path $bRoot $relModel))
            if ($bs.mode -eq '018')     { [Fc3dPkgD]::BuildBall018($origBmp, $brandDir, $texPng, $accHex) }
            elseif ($bs.mode -eq '000') { [Fc3dPkgD]::BuildBall000($origBmp, $brandDir, $texPng) }
            else                        { [Fc3dPkgD]::BuildBall016($origBmp, $brandDir, $texPng, $accHex) }
        }
        Compile-PkgD $relModel $texPng

        # Compile 256x256 DXT3 2D menu preview thumbnail using authentic Fox Engine 3D ball.model mesh!
        $ballModelFile = Join-Path $bRoot "common\render\model\ball\$bid\ball.model"
        if (Test-Path -LiteralPath $customThumb) {
            [Fc3dPkgD]::FitCustomBallThumb($customThumb, $thumbPng)
        } else {
            [Fc3dPkgD]::BuildBallMeshThumbnail($texPng, $ballModelFile, $bid, $thumbPng)
        }
        $origThumbPath = Join-Path $bRoot $relThumb
        if (Test-Path -LiteralPath $origThumbPath) {
            Compile-PkgD $relThumb $thumbPng
        }
        # Save clean preview PNGs for instant Studio Match Balls preview
        Copy-Item -LiteralPath $thumbPng -Destination (Join-Path $ballPreviewCache "$($bid)_thumb.png") -Force
        Copy-Item -LiteralPath $texPng   -Destination (Join-Path $ballPreviewCache "$($bid)_tex.png") -Force
    }
} finally {
    if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
}

Write-Host "Authentic Football Club Package D complete: $compiled 3D DDS compiled!" -ForegroundColor Green
