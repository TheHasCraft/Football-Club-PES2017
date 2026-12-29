<#
  PES 2017 - Realistic Multi-Sponsor Stadium LED Perimeter Adboards (Package C - FOOTBALL CLUB + Parody Sponsors)
  Authentic broadcast stadium LED rotation inspired directly by user's multi-sponsor reference (ZERO LaLiga):
    01: [FC] FOOTBALL CLUB (Crisp Pure White on Matte Dark Charcoal)
    02: [FC] FOR THE CLUB  (Pure White Icon + Vivid Football Club Green wide type on Matte Charcoal)
    03: [FC] FOOTBALL CLUB | ULTIMATE TEAM (Dark Angled Charcoal)
    04: [Leaping Cat] FOREVER. FASTER. (Pure Black + Bold Condensed White)
    05: [4-Color Grid] Macrosoft Copilot (Pure Black + 4-Color Tile + Clean White)
    06: SOLAR DE AQUA (Vivid Cobalt Blue + Yellow Crest + Glossy Mineral Water Bottle)
    07: Super Eats (Vivid Emerald Green #06C167 + Bold Geometric Black)
    08: N I S S E N (Pure Black + Wide Geometric Tracked Pure White)
    09: P E S N  SPORTS (Crisp Pure White LED + Broadcast Red Sliced ESPN-style PESN — cohesive with LIVE | PESN TV bug!)
  Compiles all 63 generic/non-licensed stadium & mode adboards (WESYS DXT1, 6 mipmaps) into workspace\staging\common\bg\model\bg\bill\.
  Preserves ALL licensed competition adboards (UCL, UEL, USC, ACL, Ligue 1/2, Eredivisie, Brasileiro, National Teams) 100% authentic!
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"
. "$PSScriptRoot\dds_compiler.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcAdboardsPkgC').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;

public static class FcAdboardsPkgC {
    static Graphics HQ(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    static void DrawBrandFit(Graphics g, string pngPath, float x, float y, float w, float h) {
        using (var img = new Bitmap(pngPath)) {
            float sc = Math.Min(w / img.Width, h / img.Height);
            float dw = img.Width * sc, dh = img.Height * sc;
            g.DrawImage(img, x + (w - dw) * 0.5f, y + (h - dh) * 0.5f, dw, dh);
        }
    }

    static void DrawBrandIcon(Graphics g, string pngPath, float cx, float cy, float targetH) {
        using (var img = new Bitmap(pngPath)) {
            float sc = targetH / img.Height;
            float dw = img.Width * sc, dh = targetH;
            g.DrawImage(img, cx - dw * 0.5f, cy - dh * 0.5f, dw, dh);
        }
    }

    static void DrawSubtleDarkFacets(Graphics g, int W, int H) {
        using (var br1 = new SolidBrush(Color.FromArgb(14, 255, 255, 255)))
        using (var br2 = new SolidBrush(Color.FromArgb(20, 0, 0, 0))) {
            g.FillPolygon(br1, new PointF[] { new PointF(0, 0), new PointF(340, 0), new PointF(210, H), new PointF(0, H) });
            g.FillPolygon(br2, new PointF[] { new PointF(680, 0), new PointF(W, 0), new PointF(W, H), new PointF(810, H) });
        }
    }

    // Sleek athletic leaping panther/puma vector silhouette (sharp feline ears, arched spine, extended front pounce, long sweeping tail!)
    static void DrawLeapingCat(Graphics g, float ox, float oy, float sc, Color col) {
        GraphicsState st = g.Save();
        g.TranslateTransform(ox, oy);
        g.ScaleTransform(sc, sc);
        using (var br = new SolidBrush(col)) {
            // 1) Sleek arched torso + muscular hind haunch + sharp head with pointed ears
            PointF[] mainBody = new PointF[] {
                new PointF(20, 26),  // hip top
                new PointF(36, 23),  // lower back
                new PointF(56, 25),  // mid back dip
                new PointF(76, 17),  // shoulders rising
                new PointF(92, 10),  // neck top
                new PointF(99, 4),   // ear tip
                new PointF(103, 9),  // forehead
                new PointF(112, 10), // snout tip
                new PointF(110, 15), // jaw
                new PointF(99, 17),  // throat
                new PointF(90, 25),  // chest front
                new PointF(72, 34),  // ribcage
                new PointF(50, 35),  // tucked belly
                new PointF(35, 39),  // inner thigh
                new PointF(22, 34)   // lower hip
            };
            g.FillPolygon(br, mainBody);

            // 2) Outstretched leaping front legs reaching forward-up & forward-down
            PointF[] frontLeg1 = new PointF[] { new PointF(88, 22), new PointF(115, 7), new PointF(119, 11), new PointF(93, 27) };
            PointF[] frontLeg2 = new PointF[] { new PointF(84, 27), new PointF(104, 38), new PointF(100, 44), new PointF(79, 32) };
            g.FillPolygon(br, frontLeg1);
            g.FillPolygon(br, frontLeg2);

            // 3) Powerful rear springing legs extending downward
            PointF[] hindLeg1 = new PointF[] { new PointF(23, 31), new PointF(37, 36), new PointF(47, 72), new PointF(41, 74), new PointF(28, 44), new PointF(18, 37) };
            PointF[] hindLeg2 = new PointF[] { new PointF(17, 33), new PointF(27, 42), new PointF(26, 62), new PointF(20, 62), new PointF(19, 43), new PointF(12, 36) };
            g.FillPolygon(br, hindLeg1);
            g.FillPolygon(br, hindLeg2);
        }
        // 4) Iconic long S-curved whip tail sweeping gracefully up-left
        using (var pTail = new Pen(col, 4.6f)) {
            pTail.StartCap = LineCap.Round; pTail.EndCap = LineCap.Round;
            g.DrawBezier(pTail, new PointF(21, 28), new PointF(6, 28), new PointF(-2, 16), new PointF(-12, 6));
        }
        g.Restore(st);
    }

    // Realistic horizontal cobalt-blue mineral water bottle (matching Row 6 Solan-style stadium LED board!)
    static void DrawHorizontalWaterBottle(Graphics g, float x, float y, float w, float h) {
        float bodyW = w * 0.72f;
        float neckW = w * 0.14f;
        float capW  = w * 0.10f;
        float cy = y + h * 0.5f;

        // Soft ambient dark drop glow behind bottle
        using (var brSh = new SolidBrush(Color.FromArgb(95, 0, 12, 48)))
            g.FillRectangle(brSh, x + 6, y + h - 8, bodyW + neckW, 10);

        // Main glossy cobalt cylindrical bottle body
        RectangleF rBody = new RectangleF(x, y, bodyW, h);
        using (var gp = new GraphicsPath()) {
            float rad = 14f;
            gp.AddArc(rBody.Left, rBody.Top, rad * 2, rad * 2, 180, 90);
            gp.AddArc(rBody.Right - rad * 2, rBody.Top, rad * 2, rad * 2, 270, 90);
            gp.AddArc(rBody.Right - rad * 2, rBody.Bottom - rad * 2, rad * 2, rad * 2, 0, 90);
            gp.AddArc(rBody.Left, rBody.Bottom - rad * 2, rad * 2, rad * 2, 90, 90);
            gp.CloseFigure();

            var cb = new ColorBlend();
            cb.Positions = new float[] { 0.0f, 0.22f, 0.45f, 0.72f, 1.0f };
            cb.Colors = new Color[] {
                Color.FromArgb(255, 8, 42, 150),
                Color.FromArgb(255, 45, 138, 255),
                Color.FromArgb(255, 16, 72, 215),
                Color.FromArgb(255, 6, 36, 138),
                Color.FromArgb(255, 18, 92, 228)
            };
            using (var lb = new LinearGradientBrush(rBody, Color.Blue, Color.DarkBlue, 90f)) {
                lb.InterpolationColors = cb;
                g.FillPath(lb, gp);
            }
            // Subtle molded ribs on bottle
            using (var pRib = new Pen(Color.FromArgb(55, 180, 225, 255), 2f)) {
                g.DrawLine(pRib, x + 28, y + 6, x + 28, y + h - 6);
                g.DrawLine(pRib, x + bodyW - 34, y + 6, x + bodyW - 34, y + h - 6);
            }
            // Center translucent mineral label band
            using (var brLbl = new SolidBrush(Color.FromArgb(145, 8, 32, 118)))
                g.FillRectangle(brLbl, x + bodyW * 0.30f, y + 4, bodyW * 0.38f, h - 8);
            // Crisp specular top glass highlight streak
            using (var brHi = new SolidBrush(Color.FromArgb(125, 215, 240, 255)))
                g.FillRectangle(brHi, x + 14, y + 9, bodyW - 28, 7);
            using (var pOut = new Pen(Color.FromArgb(160, 110, 185, 255), 1.6f))
                g.DrawPath(pOut, gp);
        }

        // Tapered glass bottle shoulder/neck
        float nx0 = x + bodyW - 4;
        float nx1 = nx0 + neckW;
        PointF[] neck = new PointF[] {
            new PointF(nx0, y + 8), new PointF(nx1, cy - h * 0.24f),
            new PointF(nx1, cy + h * 0.24f), new PointF(nx0, y + h - 8)
        };
        using (var lbN = new LinearGradientBrush(new PointF(nx0, y), new PointF(nx0, y + h),
            Color.FromArgb(255, 52, 145, 255), Color.FromArgb(255, 8, 42, 155))) {
            g.FillPolygon(lbN, neck);
        }

        // Crisp white/silver bottle cap + royal blue tamper ring
        float cx0 = nx1 - 1;
        RectangleF rCap = new RectangleF(cx0, cy - h * 0.27f, capW, h * 0.54f);
        using (var lbC = new LinearGradientBrush(rCap, Color.FromArgb(255, 248, 250, 252), Color.FromArgb(255, 188, 198, 210), 90f))
            g.FillRectangle(lbC, rCap);
        using (var brRing = new SolidBrush(Color.FromArgb(255, 22, 108, 242)))
            g.FillRectangle(brRing, cx0 + 2, rCap.Top, 6, rCap.Height);
        using (var pCap = new Pen(Color.FromArgb(140, 255, 255, 255), 1.2f))
            g.DrawRectangle(pCap, rCap.X, rCap.Y, rCap.Width, rCap.Height);
    }

    // Wide tracked custom geometric wordmark (matching authentic NISSAN wide flat aesthetic -> N I S S E N!)
    static void DrawWideGeometricWord(Graphics g, string word, float x, float y, float w, float h, Color col) {
        using (var gp = new GraphicsPath())
        using (var fam = new FontFamily("Segoe UI"))
        using (var sf = new StringFormat(StringFormat.GenericTypographic)) {
            float spacing = 74f;
            for (int i = 0; i < word.Length; i++) {
                gp.AddString(word[i].ToString(), fam, (int)FontStyle.Bold, 66f, new PointF(i * spacing, 0f), sf);
            }
            // Wide athletic horizontal stretch (1.82x) matching Nissan's unmistakable wide geometric letterforms!
            using (var mat = new Matrix(1.82f, 0f, 0f, 0.88f, 0f, 0f)) gp.Transform(mat);
            RectangleF b = gp.GetBounds();
            float sc = Math.Min(w / b.Width, h / b.Height);
            float dw = b.Width * sc, dh = b.Height * sc;
            using (var fit = new Matrix(sc, 0f, 0f, sc, x + (w - dw) * 0.5f - b.Left * sc, y + (h - dh) * 0.5f - b.Top * sc))
                gp.Transform(fit);
            using (var br = new SolidBrush(col)) g.FillPath(br, gp);
        }
    }

    // Iconic ESPN-style sliced slanted "PESN" LED board (replaces white LaLiga slot to keep authentic white contrast + tie in LIVE | PESN!)
    static void DrawPesnLedLogo(Graphics g, float x, float y, float w, float h, Color fillCol, Color sliceBgCol) {
        using (var gp = new GraphicsPath())
        using (var fam = new FontFamily("Arial Black"))
        using (var sf = new StringFormat(StringFormat.GenericTypographic)) {
            float[] xs = new float[] { 0f, 44f, 88f, 134f };
            string[] lets = new string[] { "P", "E", "S", "N" };
            for (int k = 0; k < 4; k++) gp.AddString(lets[k], fam, (int)FontStyle.Bold, 68f, new PointF(xs[k], 0f), sf);
            using (var mat = new Matrix(1.36f, 0f, -0.30f, 0.94f, 0f, 0f)) gp.Transform(mat);
            RectangleF b = gp.GetBounds();
            float sc = Math.Min(w / b.Width, h / b.Height);
            float dw = b.Width * sc, dh = b.Height * sc;
            using (var fit = new Matrix(sc, 0f, 0f, sc, x + (w - dw) * 0.5f - b.Left * sc, y + (h - dh) * 0.5f - b.Top * sc))
                gp.Transform(fit);
            b = gp.GetBounds();
            using (var br = new SolidBrush(fillCol)) g.FillPath(br, gp);
            using (var brCut = new SolidBrush(sliceBgCol))
                g.FillRectangle(brCut, b.Left - 8f, b.Top + b.Height * 0.30f, b.Width + 16f, b.Height * 0.145f);
        }
    }

    static void ApplySubtleLedTexture(Graphics g, int W, int H) {
        using (var p = new Pen(Color.FromArgb(16, 0, 0, 0), 1f)) {
            for (int y = 0; y < H; y += 4) g.DrawLine(p, 0, y, W, y);
        }
        using (var brEdge = new SolidBrush(Color.FromArgb(175, 6, 8, 10))) {
            g.FillRectangle(brEdge, 0, 0, W, 2);
            g.FillRectangle(brEdge, 0, H - 2, W, 2);
        }
    }

    static void SaveDownsampled(Bitmap hiRes, string outPng) {
        Directory.CreateDirectory(Path.GetDirectoryName(outPng));
        using (var lo = new Bitmap(512, 64, PixelFormat.Format32bppArgb)) {
            using (var g = HQ(lo)) {
                g.CompositingQuality = CompositingQuality.HighQuality;
                g.DrawImage(hiRes, 0, 0, 512, 64);
            }
            lo.Save(outPng, ImageFormat.Png);
        }
    }

    static Color ParseHex(string hex) {
        hex = (hex ?? "#11E86A").Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(255, 17, 232, 106);
        return Color.FromArgb(255, Convert.ToInt32(hex.Substring(0,2),16), Convert.ToInt32(hex.Substring(2,2),16), Convert.ToInt32(hex.Substring(4,2),16));
    }

    public static void BuildPanel(int id, string brandDir, string outPng, string accentHex) {
        const int W = 1024, H = 128;
        Color black    = Color.FromArgb(255, 8, 10, 13);
        Color charcoal = Color.FromArgb(255, 20, 23, 27);
        Color eaGreen  = ParseHex(accentHex); // Active Football Club Theme Accent
        Color uberGrn  = Color.FromArgb(255, 6, 193, 103);  // Authentic Uber Eats Emerald #06C167
        Color cobalt   = Color.FromArgb(255, 0, 56, 168);   // Vivid Solan Royal Cobalt #0038A8
        Color white    = Color.FromArgb(255, 255, 255, 255);
        Color pesnRed  = Color.FromArgb(255, 224, 24, 38);

        string icoW  = Path.Combine(brandDir, "icon_white.png");
        string lkpW  = Path.Combine(brandDir, "lockup_white.png");
        string lkpGW = Path.Combine(brandDir, "lockup_green_white.png");

        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp))
        using (var sfC = new StringFormat()) {
            sfC.Alignment = StringAlignment.Center;
            sfC.LineAlignment = StringAlignment.Center;
            sfC.FormatFlags = StringFormatFlags.NoWrap;

            if (id == 1) {
                // Panel 01 (Ref Row 1): Matte Dark Charcoal + Crisp Pure White [FC] FOOTBALL CLUB!
                g.Clear(charcoal);
                DrawSubtleDarkFacets(g, W, H);
                DrawBrandFit(g, lkpW, 240f, 18f, 544f, 92f);
            }
            else if (id == 2) {
                // Panel 02 (Ref Row 2): Matte Dark Charcoal + Pure White Triangle Icon + Wide Bold Vivid Green "FOR THE CLUB"!
                g.Clear(charcoal);
                DrawSubtleDarkFacets(g, W, H);
                DrawBrandIcon(g, icoW, 152f, 64f, 76f);
                // Wide heavy futuristic sans "FOR THE CLUB" in vivid Football Club Green #11E86A
                using (var gp = new GraphicsPath())
                using (var fam = new FontFamily("Arial Black"))
                using (var sfT = new StringFormat(StringFormat.GenericTypographic)) {
                    gp.AddString("FOR THE CLUB", fam, (int)FontStyle.Bold, 54f, new PointF(0, 0), sfT);
                    using (var mat = new Matrix(1.28f, 0f, 0f, 0.90f, 0f, 0f)) gp.Transform(mat);
                    RectangleF b = gp.GetBounds();
                    float sc = Math.Min(690f / b.Width, 62f / b.Height);
                    using (var fit = new Matrix(sc, 0f, 0f, sc, 236f - b.Left * sc, (H - b.Height * sc) * 0.5f - b.Top * sc))
                        gp.Transform(fit);
                    using (var brG = new SolidBrush(eaGreen)) g.FillPath(brG, gp);
                }
            }
            else if (id == 3) {
                // Panel 03 (Ref Row 8 — replaces LaLiga): Dark Angled Charcoal + [FC] FOOTBALL CLUB | ULTIMATE TEAM!
                g.Clear(charcoal);
                DrawSubtleDarkFacets(g, W, H);
                DrawBrandFit(g, lkpGW, 150f, 22f, 410f, 84f);
                // Stacked bold italic white "ULTIMATE / TEAM" matching Row 8!
                using (var fUt = new Font("Arial Black", 32f, FontStyle.Italic, GraphicsUnit.Pixel))
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("ULTIMATE", fUt, brW, 594f, 24f);
                    g.DrawString("TEAM",     fUt, brW, 590f, 62f);
                }
            }
            else if (id == 4) {
                // Panel 04 (Ref Row 4): Pure Black + Sleek Leaping Cat Silhouette + Tall Condensed Bold White "FOREVER. FASTER." (centered!)
                g.Clear(black);
                string catPng = Path.Combine(brandDir, "cat_leap_white.png");
                if (File.Exists(catPng)) {
                    DrawBrandFit(g, catPng, 134f, 16f, 148f, 96f);
                } else {
                    DrawLeapingCat(g, 132f, 18f, 1.24f, white);
                }
                using (var fFast = new Font("Bahnschrift Condensed", 82f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brW = new SolidBrush(white))
                using (var sfL = new StringFormat(StringFormatFlags.NoWrap)) {
                    sfL.LineAlignment = StringAlignment.Center;
                    g.DrawString("FOREVER. FASTER.", fFast, brW, 314f, 67f, sfL);
                }
            }
            else if (id == 5) {
                // Panel 05 (Ref Row 5 — Parody): Pure Black + Iconic 4-Color Window Tile + "Macrosoft Copilot" (centered!)
                g.Clear(black);
                int tx = 162, ty = 22, sq = 39, gap = 6;
                using (var brR = new SolidBrush(Color.FromArgb(255, 242, 80, 34)))  g.FillRectangle(brR, tx, ty, sq, sq);
                using (var brG = new SolidBrush(Color.FromArgb(255, 127, 186, 0)))  g.FillRectangle(brG, tx + sq + gap, ty, sq, sq);
                using (var brB = new SolidBrush(Color.FromArgb(255, 0, 164, 239)))  g.FillRectangle(brB, tx, ty + sq + gap, sq, sq);
                using (var brY = new SolidBrush(Color.FromArgb(255, 255, 185, 0)))  g.FillRectangle(brY, tx + sq + gap, ty + sq + gap, sq, sq);

                using (var fMs = new Font("Segoe UI Semibold", 64f, FontStyle.Regular, GraphicsUnit.Pixel))
                using (var brW = new SolidBrush(white))
                using (var sfL = new StringFormat(StringFormatFlags.NoWrap)) {
                    sfL.LineAlignment = StringAlignment.Center;
                    g.DrawString("Macrosoft Copilot", fMs, brW, 272f, 62f, sfL);
                }
            }
            else if (id == 6) {
                // Panel 06 (Ref Row 6 — Parody): Vivid Cobalt Royal Blue + Yellow Crest "SOLAR DE AQUA" + Horizontal Glossy Blue Water Bottle!
                g.Clear(cobalt);
                using (var lb = new LinearGradientBrush(new Rectangle(0, 0, W, H),
                    Color.FromArgb(255, 0, 68, 192), Color.FromArgb(255, 0, 42, 136), 90f)) g.FillRectangle(lb, 0, 0, W, H);
                // Left yellow framed mineral water emblem
                Rectangle rCrest = new Rectangle(126, 16, 134, 90);
                using (var brY = new SolidBrush(Color.FromArgb(255, 250, 214, 34))) g.FillRectangle(brY, rCrest);
                using (var pIn = new Pen(Color.FromArgb(255, 0, 56, 168), 3f)) g.DrawRectangle(pIn, rCrest.X + 5, rCrest.Y + 5, rCrest.Width - 10, rCrest.Height - 10);
                using (var fTop = new Font("Bahnschrift Condensed", 34f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fSub = new Font("Bahnschrift Condensed", 20f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brBl = new SolidBrush(Color.FromArgb(255, 0, 46, 148))) {
                    g.DrawString("SOLAR", fTop, brBl, new RectangleF(rCrest.X, rCrest.Y + 12, rCrest.Width, 38), sfC);
                    g.DrawString("DE AQUA", fSub, brBl, new RectangleF(rCrest.X, rCrest.Y + 52, rCrest.Width, 24), sfC);
                }
                // Small bottom crest seal circle
                using (var brSeal = new SolidBrush(Color.FromArgb(255, 0, 74, 198))) g.FillEllipse(brSeal, 177, 94, 32, 26);
                using (var pSeal  = new Pen(Color.FromArgb(255, 250, 214, 34), 2f)) g.DrawEllipse(pSeal, 177, 94, 32, 26);
                // Horizontal glossy blue mineral bottle on right (exact Row 6 visual!)
                DrawHorizontalWaterBottle(g, 520f, 18f, 388f, 92f);
            }
            else if (id == 7) {
                // Panel 07 (Ref Row 7 — Parody): Full-Bleed Vivid Emerald Green (#06C167) + Giant Bold Geometric Black "Super Eats"!
                g.Clear(uberGrn);
                using (var fU1 = new Font("Segoe UI Semibold", 94f, FontStyle.Regular, GraphicsUnit.Pixel))
                using (var fU2 = new Font("Segoe UI", 94f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brK = new SolidBrush(black))
                using (var sfL = new StringFormat(StringFormatFlags.NoWrap)) {
                    sfL.LineAlignment = StringAlignment.Center;
                    SizeF s1 = g.MeasureString("Super ", fU1, 800, sfL);
                    SizeF s2 = g.MeasureString("Eats", fU2, 800, sfL);
                    float total = s1.Width + s2.Width - 18f;
                    float sx = (W - total) * 0.5f;
                    g.DrawString("Super", fU1, brK, sx, 60f, sfL);
                    g.DrawString("Eats",  fU2, brK, sx + s1.Width - 18f, 60f, sfL);
                }
            }
            else if (id == 8) {
                // Panel 08 (Ref Row 8 — Parody): Pure Black + Wide Flat Geometric Tracked Pure White "N I S S E N"!
                g.Clear(black);
                DrawWideGeometricWord(g, "NISSEN", 76f, 20f, 872f, 88f, white);
            }
            else {
                // Panel 09 (White Contrast Slot replacing LaLiga — Cohesive TV Broadcast Partner!): Crisp Pure White + Sliced Red "PESN"!
                g.Clear(white);
                DrawPesnLedLogo(g, 190f, 22f, 410f, 84f, pesnRed, white);
                using (var fSp = new Font("Bahnschrift Condensed", 52f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brK = new SolidBrush(black))
                using (var sfL = new StringFormat(StringFormatFlags.NoWrap)) {
                    sfL.LineAlignment = StringAlignment.Center;
                    g.DrawString("SPORTS", fSp, brK, 628f, 66f, sfL);
                }
            }

            ApplySubtleLedTexture(g, W, H);
            SaveDownsampled(bmp, outPng);
        }
    }
}
"@
}

$modRoot  = Split-Path -Parent $PSScriptRoot
$theme    = Get-ModThemeConfig -ModRoot $modRoot
$bRoot    = Join-Path $modRoot 'workspace\vanilla_backup\matchday_overhaul'
$liveDir  = Join-Path $modRoot 'workspace\staging'
$outDir   = Join-Path ([IO.Path]::GetTempPath()) ("pes2017_pkgC_" + [Guid]::NewGuid().ToString('N').Substring(0,8))
$brandDir = Join-Path $modRoot 'assets\brand_flat'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'fc_brand_logo.ps1')
if ($LASTEXITCODE -ne 0) { throw "fc_brand_logo.ps1 failed" }

$compiled = 0
try {
    Write-Host "Generating 9 Realistic Multi-Sponsor Stadium LED Adboard PNGs (temp 512x64, theme=$($theme.preset))..." -ForegroundColor Cyan
    $panelPngs = @{}
    for ($i = 1; $i -le 9; $i++) {
        $p = Join-Path $outDir ("adboard_fc_{0:D2}.png" -f $i)
        [FcAdboardsPkgC]::BuildPanel($i, $brandDir, $p, $theme.colors.accentPrimary)
        $panelPngs[$i] = $p
        Write-Host ("  [PNG OK] adboard_fc_{0:D2}.png" -f $i) -ForegroundColor Green
    }

    Write-Host "`nCompiling 63 WESYS DXT1 mipmapped LED Adboards into workspace\staging..." -ForegroundColor Cyan
    $billRoot = Join-Path $bRoot 'common\bg\model\bg\bill'
    if (-not (Test-Path -LiteralPath $billRoot)) {
        throw "Missing vanilla stadium adboard backup folder: $billRoot"
    }
    Get-ChildItem $billRoot -Recurse -Filter *.dds | Sort-Object FullName | ForEach-Object {
        if ($_.Name -match 'normal') { return }
        $rel = $_.FullName.Substring($bRoot.Length + 1)
        $panelId = 1
        if ($_.Name -match '01_00|face_01|knm_00')      { $panelId = 1 }
        elseif ($_.Name -match '02_00|face_02|knm_01')  { $panelId = 2 }
        elseif ($_.Name -match '03_00')                 { $panelId = 3 }
        elseif ($_.Name -match '04_00')                 { $panelId = 4 }
        elseif ($_.Name -match '05_00')                 { $panelId = 5 }
        elseif ($_.Name -match '06_00')                 { $panelId = 6 }
        elseif ($_.Name -match '07_00')                 { $panelId = 7 }
        elseif ($_.Name -match 'sp_g_00')               { $panelId = 8 }
        elseif ($_.Name -match 'wep_l_')                { $panelId = 9 }

        # Rotate sponsor mix naturally across different generic stadiums so all 9 boards appear vividly!
        if ($rel -match 'st002|st023') { $panelId = (($panelId + 2) % 9) + 1 }
        elseif ($rel -match 'st016|st028') { $panelId = (($panelId + 4) % 9) + 1 }

        $dest = Join-Path $liveDir $rel
        [Pes2017DdsCompiler]::CompileFromOriginal($_.FullName, $panelPngs[$panelId], $dest)
        $compiled++
    }
    if ($compiled -eq 0) { throw "No stadium adboard .dds files found under $billRoot" }
} finally {
    if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
}

Write-Host "Package C complete: $compiled realistic multi-sponsor LED Adboards compiled (100% licensed boards untouched)!" -ForegroundColor Green
