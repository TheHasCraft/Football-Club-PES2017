<#
  PES 2017 - Football Club Pre-Match/Pause Menu Icons (20) & Generic Competition Logos/Banners (21) Composer
  Outputs crisp 1:1 PNGs into assets\menu_compes\ (compiled by build_mod_bins.ps1):
    - icons\   : 20 x 150x96 pure-white crisp Football Club vector monochrome icons (incl. PS5 DualSense for operationList!)
    - logos\   : 10 x 216x216 FOOTBALL CLUB generic competition emblems
    - banners\ : 11 x 1422x132 / 1024x128 Football Club generic competition banners (UEFA UCL/UEL/USC untouched!)
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcMenuCompesComposer').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;

public static class FcMenuCompesComposer {
    static Color Hex(int a, string hex) {
        hex = hex.Trim().TrimStart('#');
        return Color.FromArgb(a,
            Convert.ToInt32(hex.Substring(0, 2), 16),
            Convert.ToInt32(hex.Substring(2, 2), 16),
            Convert.ToInt32(hex.Substring(4, 2), 16));
    }

    static Graphics HQ(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    static GraphicsPath RoundedRect(float x, float y, float w, float h, float r) {
        var p = new GraphicsPath();
        float d = Math.Min(r * 2f, Math.Min(w, h));
        p.AddArc(x, y, d, d, 180, 90);
        p.AddArc(x + w - d, y, d, d, 270, 90);
        p.AddArc(x + w - d, y + h - d, d, d, 0, 90);
        p.AddArc(x, y + h - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    static GraphicsPath AngularShield(float cx, float cy, float w, float h) {
        float hw = w * 0.5f, hh = h * 0.5f;
        var gp = new GraphicsPath();
        gp.AddPolygon(new PointF[] {
            new PointF(cx - hw, cy - hh),
            new PointF(cx + hw, cy - hh),
            new PointF(cx + hw, cy + hh * 0.28f),
            new PointF(cx,      cy + hh),
            new PointF(cx - hw, cy + hh * 0.28f)
        });
        return gp;
    }

    static void DrawFit(Graphics g, string pngPath, float x, float y, float w, float h, float alpha) {
        using (var img = new Bitmap(pngPath)) {
            float sc = Math.Min(w / img.Width, h / img.Height);
            float dw = img.Width * sc, dh = img.Height * sc;
            float dx = x + (w - dw) * 0.5f, dy = y + (h - dh) * 0.5f;
            if (alpha >= 0.999f) g.DrawImage(img, dx, dy, dw, dh);
            else {
                var cm = new ColorMatrix { Matrix33 = alpha };
                using (var ia = new ImageAttributes()) {
                    ia.SetColorMatrix(cm);
                    g.DrawImage(img, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(dw), (int)Math.Round(dh)),
                                0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                }
            }
        }
    }

    static void DrawGear(Graphics g, float cx, float cy, float rOuter, float rInner, float rHole, int teeth, Brush br) {
        var pts = new PointF[teeth * 4];
        for (int i = 0; i < teeth; i++) {
            double a0 = (i * 2.0 * Math.PI) / teeth;
            double step = (2.0 * Math.PI) / (teeth * 4);
            pts[i * 4 + 0] = new PointF(cx + (float)(Math.Cos(a0) * rInner),            cy + (float)(Math.Sin(a0) * rInner));
            pts[i * 4 + 1] = new PointF(cx + (float)(Math.Cos(a0 + step * 0.7) * rOuter), cy + (float)(Math.Sin(a0 + step * 0.7) * rOuter));
            pts[i * 4 + 2] = new PointF(cx + (float)(Math.Cos(a0 + step * 2.1) * rOuter), cy + (float)(Math.Sin(a0 + step * 2.1) * rOuter));
            pts[i * 4 + 3] = new PointF(cx + (float)(Math.Cos(a0 + step * 2.8) * rInner), cy + (float)(Math.Sin(a0 + step * 2.8) * rInner));
        }
        using (var gp = new GraphicsPath()) {
            gp.FillMode = FillMode.Alternate;
            gp.AddPolygon(pts);
            gp.AddEllipse(cx - rHole, cy - rHole, rHole * 2f, rHole * 2f);
            g.FillPath(br, gp);
        }
    }

    static void DrawPerson(Graphics g, float cx, float cy, float sc, Brush br) {
        g.FillEllipse(br, cx - 12f * sc, cy - 28f * sc, 24f * sc, 24f * sc);
        using (var gp = new GraphicsPath()) {
            gp.AddArc(cx - 24f * sc, cy + 1f * sc, 48f * sc, 36f * sc, 180, 180);
            gp.AddLine(cx + 24f * sc, cy + 19f * sc, cx + 24f * sc, cy + 28f * sc);
            gp.AddLine(cx + 24f * sc, cy + 28f * sc, cx - 24f * sc, cy + 28f * sc);
            gp.CloseFigure();
            g.FillPath(br, gp);
        }
    }

    static void DrawStar(Graphics g, float cx, float cy, float rOut, float rIn, Brush br) {
        var pts = new PointF[10];
        for (int i = 0; i < 10; i++) {
            double a = -Math.PI / 2.0 + i * Math.PI / 5.0;
            float r = (i % 2 == 0) ? rOut : rIn;
            pts[i] = new PointF(cx + (float)(Math.Cos(a) * r), cy + (float)(Math.Sin(a) * r));
        }
        g.FillPolygon(br, pts);
    }

    // =========================================================================
    // PART 1: 20 Crisp Modern Football Club Monochrome Vector Icons (150x96 ARGB8888)
    // Pure White + Alpha so PES 2017's native active/inactive tinting works 100%!
    // =========================================================================
    public static void BuildAllMatchMenuIcons(string outDir) {
        Directory.CreateDirectory(outDir);
        string[] names = new string[] {
            "cameraSetting", "friend", "gamePlan", "generalSetting", "highlight",
            "operationList", "playerRecord", "proceed", "replay", "shop",
            "sideSetting", "stadiumSelect", "tacticsData", "toTeamSelect", "toTopmenu",
            "toVersusMenu", "uniformSelect", "usePlayerSelect", "userList", "userRating"
        };

        Color W = Color.FromArgb(255, 255, 255, 255);
        Color W75 = Color.FromArgb(190, 255, 255, 255);

        foreach (string name in names) {
            using (var bmp = new Bitmap(150, 96, PixelFormat.Format32bppArgb))
            using (var g = HQ(bmp))
            using (var br = new SolidBrush(W))
            using (var brSoft = new SolidBrush(W75))
            using (var pen = new Pen(W, 4.5f))
            using (var penThin = new Pen(W, 3.0f))
            using (var clr = new SolidBrush(Color.Transparent)) {
                g.Clear(Color.Transparent);
                pen.LineJoin = LineJoin.Miter;
                penThin.LineJoin = LineJoin.Miter;
                float cx = 75f, cy = 48f;

                switch (name) {
                    case "cameraSetting": {
                        // Sleek modern broadcast cinema camera
                        using (var body = RoundedRect(36f, 34f, 56f, 38f, 6f)) g.FillPath(br, body);
                        // Lens cone
                        g.FillPolygon(br, new PointF[] { new PointF(95f, 43f), new PointF(118f, 33f), new PointF(118f, 73f), new PointF(95f, 63f) });
                        // Sleek top matte viewfinder rail + dual minimalist reels
                        g.DrawEllipse(pen, 41f, 14f, 18f, 18f);
                        g.DrawEllipse(pen, 65f, 14f, 18f, 18f);
                        // Cutout rec ring inside body
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.FillEllipse(clr, 56f, 45f, 16f, 16f);
                        g.CompositingMode = CompositingMode.SourceOver;
                        g.FillEllipse(br, 60f, 49f, 8f, 8f);
                        break;
                    }
                    case "friend": {
                        // Crisp minimal geometric circle frame + clean user silhouette
                        g.DrawEllipse(pen, 35f, 8f, 80f, 80f);
                        using (var clip = new GraphicsPath()) {
                            clip.AddEllipse(38f, 11f, 74f, 74f);
                            g.SetClip(clip);
                            DrawPerson(g, cx, cy + 12f, 1.05f, br);
                            g.ResetClip();
                        }
                        break;
                    }
                    case "gamePlan": {
                        // Razor-sharp Football Club vertical tactical pitch + formation dots
                        g.DrawRectangle(pen, 44f, 10f, 62f, 76f);
                        g.DrawLine(penThin, 44f, 48f, 106f, 48f);
                        g.DrawEllipse(penThin, 65f, 38f, 20f, 20f);
                        g.DrawRectangle(penThin, 58f, 10f, 34f, 14f);
                        g.DrawRectangle(penThin, 58f, 72f, 34f, 14f);
                        // Crisp tactical player nodes (4-3-3 diamond accents)
                        foreach (var pt in new PointF[] { new PointF(75, 29), new PointF(57, 61), new PointF(93, 61) }) {
                            g.FillEllipse(br, pt.X - 4.2f, pt.Y - 4.2f, 8.4f, 8.4f);
                        }
                        break;
                    }
                    case "generalSetting": {
                        // Crisp modern dual precision gears
                        DrawGear(g, 60f, 42f, 26f, 20f, 9f, 8, br);
                        DrawGear(g, 97f, 64f, 16.5f, 12.5f, 5.5f, 6, br);
                        break;
                    }
                    case "highlight": {
                        // Layered Football Club broadcast highlight frame + play triangle
                        g.DrawRectangle(penThin, 43f, 15f, 68f, 50f);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.FillRectangle(clr, 36f, 24f, 68f, 52f);
                        g.CompositingMode = CompositingMode.SourceOver;
                        g.DrawRectangle(pen, 36f, 24f, 68f, 52f);
                        // Top cinema accent bar inside frame
                        g.FillRectangle(br, 36f, 24f, 68f, 9f);
                        // Play triangle
                        g.FillPolygon(br, new PointF[] { new PointF(63f, 41f), new PointF(84f, 52f), new PointF(63f, 63f) });
                        break;
                    }
                    case "operationList": {
                        // Sleek PS5 DualSense silhouette (replaces old Xbox shape!) + crisp '?' glyph
                        using (var gp = new GraphicsPath()) {
                            PointF[] pts = new PointF[] {
                                new PointF(47f, 20f), new PointF(103f, 20f),
                                new PointF(114f, 32f), new PointF(121f, 68f),
                                new PointF(112f, 79f), new PointF(100f, 75f),
                                new PointF(92f, 59f),  new PointF(58f, 59f),
                                new PointF(50f, 75f),  new PointF(38f, 79f),
                                new PointF(29f, 68f),  new PointF(36f, 32f)
                            };
                            gp.AddClosedCurve(pts, 0.28f);
                            g.FillPath(br, gp);
                        }
                        // Crisp cutout '?' centered on DualSense touchpad
                        g.CompositingMode = CompositingMode.SourceCopy;
                        using (var fQ = new Font("Bahnschrift", 32f, FontStyle.Bold, GraphicsUnit.Pixel))
                        using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                            g.DrawString("?", fQ, clr, new RectangleF(52f, 23f, 46f, 36f), sf);
                        }
                        g.CompositingMode = CompositingMode.SourceOver;
                        break;
                    }
                    case "playerRecord": {
                        // Sleek Football Club player telemetry card + data bars
                        using (var card = new GraphicsPath()) {
                            card.AddPolygon(new PointF[] {
                                new PointF(44f, 12f), new PointF(106f, 12f),
                                new PointF(106f, 74f), new PointF(94f, 86f), new PointF(44f, 86f)
                            });
                            g.DrawPath(pen, card);
                        }
                        g.FillRectangle(br, 54f, 24f, 42f, 6f);
                        g.FillRectangle(br, 54f, 38f, 32f, 5f);
                        g.FillRectangle(br, 54f, 50f, 38f, 5f);
                        g.FillRectangle(br, 54f, 62f, 24f, 5f);
                        break;
                    }
                    case "proceed": {
                        // Crisp modern Football Club kick-off football emblem
                        g.DrawEllipse(pen, 39f, 12f, 72f, 72f);
                        // Center sharp pentagon
                        var pent = new PointF[5];
                        for (int i = 0; i < 5; i++) {
                            double a = -Math.PI / 2.0 + i * 2.0 * Math.PI / 5.0;
                            pent[i] = new PointF(cx + (float)(Math.Cos(a) * 15.5), cy + (float)(Math.Sin(a) * 15.5));
                            float ox = cx + (float)(Math.Cos(a) * 35.0), oy = cy + (float)(Math.Sin(a) * 35.0);
                            g.DrawLine(penThin, pent[i].X, pent[i].Y, ox, oy);
                        }
                        g.FillPolygon(br, pent);
                        break;
                    }
                    case "replay": {
                        // Sleek circular replay arc + crisp play arrow
                        using (var pArc = new Pen(W, 5.2f)) {
                            pArc.StartCap = LineCap.Flat; pArc.EndCap = LineCap.Flat;
                            g.DrawArc(pArc, 42f, 15f, 66f, 66f, -55f, 295f);
                        }
                        // Arrowhead on top-right of replay ring
                        g.FillPolygon(br, new PointF[] { new PointF(106f, 16f), new PointF(108f, 34f), new PointF(90f, 30f) });
                        // Centered crisp play triangle
                        g.FillPolygon(br, new PointF[] { new PointF(67f, 34f), new PointF(90f, 48f), new PointF(67f, 62f) });
                        break;
                    }
                    case "shop": {
                        // Clean minimalist geometric store/cart icon
                        g.DrawLines(pen, new PointF[] {
                            new PointF(32f, 20f), new PointF(46f, 20f),
                            new PointF(56f, 60f), new PointF(106f, 60f),
                            new PointF(115f, 30f), new PointF(49f, 30f)
                        });
                        g.DrawLine(penThin, 68f, 30f, 68f, 60f);
                        g.DrawLine(penThin, 88f, 30f, 88f, 60f);
                        g.FillEllipse(br, 57f, 68f, 12f, 12f);
                        g.FillEllipse(br, 93f, 68f, 12f, 12f);
                        break;
                    }
                    case "sideSetting": {
                        // Horizontal Football Club pitch + crisp L/R selection chevrons
                        g.DrawRectangle(pen, 28f, 18f, 94f, 60f);
                        g.DrawLine(penThin, 75f, 18f, 75f, 78f);
                        g.DrawEllipse(penThin, 65f, 38f, 20f, 20f);
                        g.DrawRectangle(penThin, 28f, 32f, 15f, 32f);
                        g.DrawRectangle(penThin, 107f, 32f, 15f, 32f);
                        g.FillPolygon(br, new PointF[] { new PointF(57f, 40f), new PointF(47f, 48f), new PointF(57f, 56f) });
                        g.FillPolygon(br, new PointF[] { new PointF(93f, 40f), new PointF(103f, 48f), new PointF(93f, 56f) });
                        break;
                    }
                    case "stadiumSelect": {
                        // Crisp architectural Football Club stadium bowl + inner pitch
                        using (var bowl = RoundedRect(24f, 16f, 102f, 64f, 28f)) g.DrawPath(pen, bowl);
                        using (var inner = RoundedRect(36f, 26f, 78f, 44f, 16f)) g.DrawPath(penThin, inner);
                        g.DrawLine(penThin, 75f, 26f, 75f, 70f);
                        g.DrawEllipse(penThin, 67f, 40f, 16f, 16f);
                        break;
                    }
                    case "tacticsData": {
                        // Clean user silhouette + angular Football Club tactical shield with crisp V
                        DrawPerson(g, 88f, 46f, 0.92f, br);
                        using (var sh = AngularShield(58f, 61f, 38f, 44f)) {
                            g.CompositingMode = CompositingMode.SourceCopy;
                            using (var padPen = new Pen(Color.Transparent, 7f)) { g.DrawPath(padPen, sh); g.FillPath(clr, sh); }
                            g.CompositingMode = CompositingMode.SourceOver;
                            g.DrawPath(pen, sh);
                            using (var fV = new Font("Bahnschrift", 22f, FontStyle.Bold, GraphicsUnit.Pixel))
                            using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                                g.DrawString("V", fV, br, new RectangleF(39f, 42f, 38f, 34f), sf);
                        }
                        break;
                    }
                    case "toTeamSelect": {
                        // Overlapping crisp angular Football Club dual club shields
                        using (var sBack = AngularShield(89f, 44f, 46f, 56f)) g.DrawPath(pen, sBack);
                        using (var sFront = AngularShield(61f, 54f, 46f, 56f)) {
                            g.CompositingMode = CompositingMode.SourceCopy;
                            using (var padPen = new Pen(Color.Transparent, 7f)) { g.DrawPath(padPen, sFront); g.FillPath(clr, sFront); }
                            g.CompositingMode = CompositingMode.SourceOver;
                            g.DrawPath(pen, sFront);
                            g.FillPolygon(br, new PointF[] { new PointF(51f, 44f), new PointF(71f, 44f), new PointF(61f, 64f) });
                        }
                        break;
                    }
                    case "toTopmenu": {
                        // Razor-sharp modern Football Club return arrow
                        g.FillPolygon(br, new PointF[] {
                            new PointF(34f, 46f), new PointF(68f, 18f), new PointF(68f, 36f),
                            new PointF(92f, 36f), new PointF(108f, 44f), new PointF(114f, 60f),
                            new PointF(112f, 78f), new PointF(101f, 62f), new PointF(88f, 55f),
                            new PointF(68f, 55f), new PointF(68f, 74f)
                        });
                        break;
                    }
                    case "toVersusMenu": {
                        // Iconic angular Football Club VS shield
                        using (var sh = AngularShield(cx, cy, 56f, 70f)) g.DrawPath(pen, sh);
                        using (var fV = new Font("Bahnschrift", 38f, FontStyle.Bold, GraphicsUnit.Pixel))
                        using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                            g.DrawString("V", fV, br, new RectangleF(47f, 20f, 56f, 50f), sf);
                        break;
                    }
                    case "uniformSelect": {
                        // Crisp modern athletic football jersey silhouette
                        PointF[] kit = new PointF[] {
                            new PointF(57f, 16f), new PointF(32f, 26f), new PointF(24f, 44f), new PointF(40f, 50f),
                            new PointF(47f, 39f), new PointF(47f, 82f), new PointF(103f, 82f), new PointF(103f, 39f),
                            new PointF(110f, 50f), new PointF(126f, 44f), new PointF(118f, 26f), new PointF(93f, 16f),
                            new PointF(84f, 26f), new PointF(66f, 26f)
                        };
                        g.FillPolygon(br, kit);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.FillRectangle(clr, 58f, 42f, 34f, 4f);
                        g.CompositingMode = CompositingMode.SourceOver;
                        break;
                    }
                    case "usePlayerSelect": {
                        // Crisp user silhouette + sleek circular right-arrow badge
                        DrawPerson(g, 88f, 46f, 0.94f, br);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.FillEllipse(clr, 36f, 40f, 42f, 42f);
                        g.CompositingMode = CompositingMode.SourceOver;
                        g.DrawEllipse(pen, 40f, 44f, 34f, 34f);
                        g.FillPolygon(br, new PointF[] {
                            new PointF(48f, 57f), new PointF(58f, 57f), new PointF(58f, 51f),
                            new PointF(68f, 61f), new PointF(58f, 71f), new PointF(58f, 65f), new PointF(48f, 65f)
                        });
                        break;
                    }
                    case "userList": {
                        // Sleek dual modern user silhouettes
                        DrawPerson(g, 92f, 44f, 0.86f, brSoft);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        DrawPerson(g, 60f, 52f, 1.04f, clr);
                        g.CompositingMode = CompositingMode.SourceOver;
                        DrawPerson(g, 60f, 52f, 0.94f, br);
                        break;
                    }
                    case "userRating": {
                        // Clean user silhouette + crisp 5-point star badge
                        DrawPerson(g, 88f, 46f, 0.94f, br);
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.FillEllipse(clr, 36f, 40f, 42f, 42f);
                        g.CompositingMode = CompositingMode.SourceOver;
                        g.DrawEllipse(pen, 40f, 44f, 34f, 34f);
                        DrawStar(g, 57f, 61f, 11.5f, 4.8f, br);
                        break;
                    }
                }

                bmp.Save(Path.Combine(outDir, "matchMenuIcon_" + name + ".png"), ImageFormat.Png);
            }
        }
    }

    // =========================================================================
    // PART 2: 10 Generic Competition Logos (216x216 ARGB8888) & 11 Banners (1422x132 / 1024x128)
    // Rebrands Konami/WEPES/myClub/IC generic competitions to FOOTBALL CLUB style (UCL untouched!)
    // =========================================================================
    static void DrawLattice(Graphics g, int W, int H, int sx, int sy, Color col) {
        using (var p = new Pen(col, 1f)) {
            for (int y = 0; y <= H; y += sy) g.DrawLine(p, 0, y, W, y);
            for (int x = -H; x <= W + H; x += sx) {
                g.DrawLine(p, x, 0, x + H * 0.65f, H);
                g.DrawLine(p, x, H, x + H * 0.65f, 0);
            }
        }
    }

    public static void BuildGenericCompes(
        string brandDir, string logoOutDir, string bannerOutDir,
        string accentPrimaryHex, string obsidianHex,
        string champTitle, string champSub, string clubSub, string nationalSub, string cupSub) {
        Directory.CreateDirectory(logoOutDir);
        Directory.CreateDirectory(bannerOutDir);

        Color obsidian = Hex(255, obsidianHex);
        Color accent   = Hex(255, accentPrimaryHex);
        Color white    = Color.FromArgb(255, 255, 255, 255);
        Color gold     = Color.FromArgb(255, 240, 198, 66);
        Color cyan     = Color.FromArgb(255, 26, 224, 214);
        Color lime     = Color.FromArgb(255, 198, 245, 62);
        Color silver   = Color.FromArgb(255, 212, 224, 238);

        string icoGreen = Path.Combine(brandDir, "icon_green.png");
        string icoWhite = Path.Combine(brandDir, "icon_white.png");
        string lkpGW    = Path.Combine(brandDir, "lockup_green_white.png");

        string tMain = string.IsNullOrWhiteSpace(champTitle) ? "FOOTBALL CLUB" : champTitle;
        var specs = new Tuple<string, string, string, Color, bool>[] {
            Tuple.Create("wePesChamp",    tMain,                string.IsNullOrWhiteSpace(champSub)    ? "CHAMPIONSHIP"       : champSub,    accent, true),
            Tuple.Create("wePesClub",     tMain,                string.IsNullOrWhiteSpace(clubSub)     ? "CLUB OPEN"          : clubSub,     white,  true),
            Tuple.Create("wePesNational", tMain,                string.IsNullOrWhiteSpace(nationalSub) ? "INTERNATIONAL OPEN" : nationalSub, gold,   true),
            Tuple.Create("konami",        tMain,                string.IsNullOrWhiteSpace(cupSub)      ? "CHAMPIONS CUP"      : cupSub,      silver, true),
            Tuple.Create("icChamp",       "INTERNATIONAL CLUB", "CHAMPIONSHIP",         gold,   false),
            Tuple.Create("icOnline",      "INTERNATIONAL CUP",  "ONLINE",               cyan,   false),
            Tuple.Create("novice",        tMain,                "NOVICE CUP",           accent, false),
            Tuple.Create("myClub",        "ULTIMATE CLUB",      "OPEN",                 lime,   false),
            Tuple.Create("myClubNovice",  "ULTIMATE CLUB",      "NOVICE CUP",           accent, false),
            Tuple.Create("myClubSim",     "ULTIMATE CLUB",      "SIM DIVISION",         silver, false),
        };

        foreach (var sp in specs) {
            string id = sp.Item1, topTitle = sp.Item2, subTitle = sp.Item3;
            Color col = sp.Item4;
            bool useFcHero = sp.Item5;

            // --- A) 216x216 Competition Logo ---
            using (var bmp = new Bitmap(216, 216, PixelFormat.Format32bppArgb))
            using (var g = HQ(bmp))
            using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.Clear(Color.Transparent);
                // Crisp angular Football Club competition shield
                using (var sh = AngularShield(108f, 76f, 114f, 124f)) {
                    using (var lb = new LinearGradientBrush(new Rectangle(50, 14, 116, 126),
                        Color.FromArgb(250, 22, 27, 34), obsidian, 90f)) g.FillPath(lb, sh);
                    using (var pOut = new Pen(col, 4.0f)) { pOut.LineJoin = LineJoin.Miter; g.DrawPath(pOut, sh); }
                }
                // Top accent bar inside shield
                using (var brA = new SolidBrush(col)) g.FillRectangle(brA, 55f, 17f, 106f, 6f);
                // Iconic hollow triangle emblem centered in shield
                DrawFit(g, useFcHero ? icoGreen : icoWhite, 66f, 36f, 84f, 68f, 1.0f);
                // Bold crisp Football Club typography beneath shield (with subtle drop-shadow for dark/light contrast)
                using (var f1 = new Font("Bahnschrift SemiBold Condensed", 23f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var f2 = new Font("Bahnschrift SemiBold", subTitle.Length > 14 ? 14f : 15.5f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brSh = new SolidBrush(Color.FromArgb(205, 6, 9, 14)))
                using (var brW = new SolidBrush(white))
                using (var brC = new SolidBrush(col)) {
                    g.DrawString(topTitle, f1, brSh, new RectangleF(5f, 147.5f, 208f, 28f), sf);
                    g.DrawString(topTitle, f1, brW,  new RectangleF(4f, 146f,   208f, 28f), sf);
                    g.DrawString(subTitle, f2, brSh, new RectangleF(5f, 176.5f, 208f, 24f), sf);
                    g.DrawString(subTitle, f2, brC,  new RectangleF(4f, 175f,   208f, 24f), sf);
                }
                bmp.Save(Path.Combine(logoOutDir, "compeLogo_" + id + ".png"), ImageFormat.Png);
            }

            // --- B) 1422x132 Competition Banner ---
            using (var bmp = new Bitmap(1422, 132, PixelFormat.Format32bppArgb))
            using (var g = HQ(bmp))
            using (var sf = new StringFormat { Alignment = StringAlignment.Near, LineAlignment = StringAlignment.Center }) {
                using (var lb = new LinearGradientBrush(new Rectangle(0, 0, 1422, 132),
                    Color.FromArgb(255, 11, 14, 19), Color.FromArgb(255, 19, 25, 32), 0f)) g.FillRectangle(lb, 0, 0, 1422, 132);
                DrawLattice(g, 1422, 132, 48, 44, Color.FromArgb(18, 255, 255, 255));

                // Subtle colored architectural angled wing on right side
                using (var brWing = new SolidBrush(Color.FromArgb(36, col))) {
                    g.FillPolygon(brWing, new PointF[] { new PointF(1080, 0), new PointF(1422, 0), new PointF(1422, 132), new PointF(1010, 132) });
                }
                using (var brSl = new SolidBrush(col)) {
                    g.FillRectangle(brSl, 0, 0, 14, 132);
                    g.FillRectangle(brSl, 0, 0, 1422, 4);
                    g.FillRectangle(brSl, 1408, 0, 14, 132);
                    g.FillPolygon(brSl, new PointF[] { new PointF(1070, 0), new PointF(1084, 0), new PointF(1014, 132), new PointF(1000, 132) });
                }

                // Centered lockup: angular crest + bold editorial competition title
                DrawFit(g, useFcHero ? lkpGW : icoWhite, 404f, 26f, useFcHero ? 210f : 86f, 80f, 1.0f);
                float textX = useFcHero ? 642f : 518f;
                using (var brDiv = new SolidBrush(Color.FromArgb(180, col))) g.FillRectangle(brDiv, textX - 18f, 30f, 4f, 72f);
                using (var fTop = new Font("Bahnschrift Condensed", 44f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fSub = new Font("Bahnschrift SemiBold", 24f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var brW = new SolidBrush(white))
                using (var brC = new SolidBrush(col)) {
                    g.DrawString(topTitle, fTop, brW, new RectangleF(textX, 20f, 520f, 48f), sf);
                    g.DrawString(subTitle, fSub, brC, new RectangleF(textX, 68f, 520f, 34f), sf);
                }

                // Watermark triangle on right wing
                DrawFit(g, icoWhite, 1185f, 18f, 160f, 96f, 0.16f);

                bmp.Save(Path.Combine(bannerOutDir, "compeBanner_" + id + ".png"), ImageFormat.Png);
            }
        }

        // --- C) evCompeDummy (1024x128) Clean Matte Obsidian Fallback Banner ---
        using (var bmp = new Bitmap(1024, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(obsidian);
            DrawLattice(g, 1024, 128, 44, 42, Color.FromArgb(16, 255, 255, 255));
            using (var brA = new SolidBrush(accent)) {
                g.FillRectangle(brA, 0, 0, 10, 128);
                g.FillRectangle(brA, 0, 0, 1024, 3);
            }
            DrawFit(g, lkpGW, 362f, 26f, 300f, 76f, 0.90f);
            bmp.Save(Path.Combine(bannerOutDir, "compeBanner_evCompeDummy.png"), ImageFormat.Png);
        }
    }
}
"@
}

$modRoot  = Split-Path -Parent $PSScriptRoot
$theme    = Get-ModThemeConfig -ModRoot $modRoot
$brandDir = Join-Path $modRoot 'assets\brand_flat'
$mcRoot   = Join-Path $modRoot 'assets\menu_compes'
powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'fc_brand_logo.ps1')
if ($LASTEXITCODE -ne 0) { throw "fc_brand_logo.ps1 failed" }

[FcMenuCompesComposer]::BuildAllMatchMenuIcons((Join-Path $mcRoot 'icons'))
[FcMenuCompesComposer]::BuildGenericCompes(
    $brandDir, (Join-Path $mcRoot 'logos'), (Join-Path $mcRoot 'banners'),
    $theme.colors.accentPrimary, $theme.colors.obsidian,
    [string]$theme.brand.compeChampTitle, [string]$theme.brand.compeChampSub,
    [string]$theme.brand.compeClubSub, [string]$theme.brand.compeNationalSub, [string]$theme.brand.compeCupSub)
Write-Host "Generated 20 Football Club Pre-Match/Pause Menu Icons + 10 Generic Compe Logos + 11 Generic Compe Banners (UCL untouched)!" -ForegroundColor Green
