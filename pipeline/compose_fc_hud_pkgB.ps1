<#
  PES 2017 - Football Club Matchday Overhaul: Package B (Full On-Pitch 3D Match HUD + Rank Arrows + Player Cards)
  1) Compiles 22 crisp Football Club On-Pitch 3D HUD RAW/DXT5 DDS directly into workspace\staging\common\render\model\game2d\:
     - d2_power_gauge / d2_power_gauge2 (128x16 flat Football Club power bar + 64x4 4-segment precision mask.dds)
     - d2_stamina_gauge (4x4 crisp Platinum-White stamina bar + 64x4 razor-clean linear mask.dds)
     - d2_fk (512x64 crisp Volt-White tapered free-kick beam)
     - d2_pk (256x256 razor-sharp Football Club penalty target reticle)
     - d2_target (128x128 segmented Volt-White passing/set-piece target ring)
     - d2_offside_line_001/002 (VAR-style clean offside broadcast line)
     - d2_manual_pass (256x64) & d2_manual_cursor (1024x128) sharp Football Club manual aim arrows
     - d2_offside (64x64 crisp broadcast linesman flag) & d2_card (32x32 sharp flat overhead card badge)
     - d2_pos_guide / d1 / d2 (256x256 PlayStyle segmented tactical ring + sharp chevrons)
     - d2_support_area / _0 / _1 (256x256 crisp Football Club tactical support rings + chevrons)
     (Player cursors d2_cursor_a & d2_cursor_c are intentionally kept 100% vanilla PES 2017!)
  2) Generates 2 TXP2 PNG masters into assets\matchday_pkgB\:
     - cmnIconRankArrow_t0_fc.png (96x96 ARGB8888)
     - cmnPlayer_t0_fc.png        (472x256 ARGB8888)
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"
. "$PSScriptRoot\dds_compiler.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcHudPkgB').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcHudPkgB {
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
        return g;
    }

    // 1) Power Gauge (128x16): Flat 90deg Football Club Accent -> Lime -> Amber -> Broadcast Crimson + crisp 25/50/75% ticks
    public static void MakePowerGauge(string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(128, 16, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            var cb = new ColorBlend();
            cb.Positions = new float[] { 0.0f, 0.48f, 0.72f, 0.88f, 1.0f };
            cb.Colors = new Color[] {
                volt,
                Color.FromArgb(255, 116, 238, 42),
                Color.FromArgb(255, 245, 178, 18),
                Color.FromArgb(255, 244, 72, 42),
                Color.FromArgb(255, 232, 24, 42)
            };
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, 128, 16), Color.White, Color.White, 0f)) {
                br.InterpolationColors = cb;
                g.FillRectangle(br, 0, 0, 128, 16);
            }
            using (var brTop = new SolidBrush(Color.FromArgb(90, 255, 255, 255))) g.FillRectangle(brTop, 0, 0, 128, 2);
            using (var brBot = new SolidBrush(Color.FromArgb(75, 8, 12, 16))) g.FillRectangle(brBot, 0, 14, 128, 2);
            // Crisp Football Club 4-segment divider ticks
            using (var brTick = new SolidBrush(Color.FromArgb(145, 8, 12, 16))) {
                g.FillRectangle(brTick, 31, 0, 2, 16);
                g.FillRectangle(brTick, 63, 0, 2, 16);
                g.FillRectangle(brTick, 95, 0, 2, 16);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 1b) Power & Stamina Gauge Fill Mask (64x4 RAW32 aMask=0):
    // PES 2017 compares fill% against horizontal ramp 0..255!
    // Power mask adds crisp 1px Football Club 4-segment notches at x=16,32,48 (255 = uncharged micro-gap); Stamina stays razor-clean linear ramp.
    public static void MakeGaugeMask(string outPng, bool segmentedPower) {
        using (var bmp = new Bitmap(64, 4, PixelFormat.Format32bppArgb)) {
            var bd = bmp.LockBits(new Rectangle(0, 0, 64, 4), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[64 * 4 * 4];
            for (int y = 0; y < 4; y++) {
                for (int x = 0; x < 64; x++) {
                    byte v = (byte)Math.Round((x * 255.0) / 63.0);
                    if (segmentedPower && (x == 16 || x == 32 || x == 48)) v = 255;
                    int o = (y * 64 + x) * 4;
                    px[o] = v; px[o + 1] = v; px[o + 2] = v; px[o + 3] = 255;
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 2) Stamina Gauge (4x4): Crisp bright Football Club Platinum-White
    public static void MakeStaminaGauge(string outPng) {
        using (var bmp = new Bitmap(4, 4, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.FromArgb(255, 240, 246, 252));
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 3) Free Kick Aim Beam (512x64): Crisp tapered Accent-White trajectory guide
    public static void MakeFkGuide(string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(512, 64, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            PointF[] beam = new PointF[] {
                new PointF(10f, 10f), new PointF(458f, 22f),
                new PointF(484f, 32f), new PointF(458f, 42f), new PointF(10f, 54f)
            };
            var cb = new ColorBlend();
            cb.Positions = new float[] { 0.0f, 0.28f, 0.72f, 1.0f };
            cb.Colors = new Color[] {
                Color.FromArgb(0, volt.R, volt.G, volt.B),
                Color.FromArgb(125, volt.R, volt.G, volt.B),
                Color.FromArgb(225, Math.Min(255, volt.R + 150), Math.Min(255, volt.G + 40), Math.Min(255, volt.B + 110)),
                Color.FromArgb(255, 255, 255, 255)
            };
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, 512, 64), Color.Transparent, Color.White, 0f)) {
                br.InterpolationColors = cb;
                g.FillPolygon(br, beam);
            }
            using (var pSpine = new Pen(Color.FromArgb(195, 255, 255, 255), 2f)) g.DrawLine(pSpine, 160f, 32f, 476f, 32f);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 4) Penalty Aim Reticle (256x256): Precision Football Club double-ring + 4 cardinal ticks
    public static void MakePkReticle(string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            using (var pHalo = new Pen(Color.FromArgb(150, 8, 12, 18), 16f)) g.DrawEllipse(pHalo, 22, 22, 212, 212);
            using (var pOuter = new Pen(Color.FromArgb(250, 246, 252, 255), 9f)) g.DrawEllipse(pOuter, 22, 22, 212, 212);
            using (var pVolt = new Pen(volt, 4.5f)) g.DrawEllipse(pVolt, 38, 38, 180, 180);
            using (var pTick = new Pen(volt, 5f)) {
                g.DrawLine(pTick, 128, 6, 128, 42);
                g.DrawLine(pTick, 128, 214, 128, 250);
                g.DrawLine(pTick, 6, 128, 42, 128);
                g.DrawLine(pTick, 214, 128, 250, 128);
            }
            using (var brC = new SolidBrush(volt)) g.FillEllipse(brC, 120, 120, 16, 16);
            using (var pC = new Pen(Color.FromArgb(240, 255, 255, 255), 2.5f)) g.DrawEllipse(pC, 120, 120, 16, 16);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 5) Passing / Set-Piece Target Ring (128x128)
    public static void MakeTargetRing(string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(128, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            using (var pHalo = new Pen(Color.FromArgb(140, 8, 12, 18), 10f)) g.DrawEllipse(pHalo, 16, 16, 96, 96);
            using (var pArc = new Pen(volt, 5.5f)) {
                g.DrawArc(pArc, 16, 16, 96, 96, 14, 62);
                g.DrawArc(pArc, 16, 16, 96, 96, 104, 62);
                g.DrawArc(pArc, 16, 16, 96, 96, 194, 62);
                g.DrawArc(pArc, 16, 16, 96, 96, 284, 62);
            }
            using (var pIn = new Pen(Color.FromArgb(230, 248, 252, 255), 2.5f)) g.DrawEllipse(pIn, 36, 36, 56, 56);
            using (var brC = new SolidBrush(volt)) g.FillEllipse(brC, 59, 59, 10, 10);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 6) VAR Broadcast Offside Line (W x 256)
    public static void MakeOffsideLine(string outPng, int W, int H, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            var cb = new ColorBlend();
            cb.Positions = new float[] { 0.0f, 0.05f, 0.25f, 0.65f, 1.0f };
            cb.Colors = new Color[] {
                Color.FromArgb(255, 255, 255, 255),
                Color.FromArgb(245, volt.R, volt.G, volt.B),
                Color.FromArgb(145, volt.R, volt.G, volt.B),
                Color.FromArgb(30, volt.R, volt.G, volt.B),
                Color.FromArgb(0, volt.R, volt.G, volt.B)
            };
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, W, H), Color.White, Color.Transparent, 90f)) {
                br.InterpolationColors = cb;
                g.FillRectangle(br, 0, 0, W, H);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 7) NEW: Manual Pass Beam (256x64) & Manual Aim Cursor (1024x128) — Crisp Football Club PlayStyle directional arrow pointing RIGHT!
    // Kept pure white/high-contrast so P1-P4 engine tinting works cleanly on any kit/grass color!
    public static void MakeManualArrow(string outPng, int W, int H) {
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            float cy = H * 0.5f;
            float tailHalf = H * 0.34f;
            float headHalf = H * 0.24f;
            float headBaseX = W * 0.88f;
            float tipX = W - 4f;

            PointF[] body = new PointF[] {
                new PointF(0f, cy - tailHalf),
                new PointF(headBaseX, cy - headHalf),
                new PointF(tipX, cy),
                new PointF(headBaseX, cy + headHalf),
                new PointF(0f, cy + tailHalf)
            };
            var cb = new ColorBlend();
            cb.Positions = new float[] { 0.0f, 0.18f, 0.62f, 1.0f };
            cb.Colors = new Color[] {
                Color.FromArgb(0, 255, 255, 255),
                Color.FromArgb(105, 255, 255, 255),
                Color.FromArgb(228, 255, 255, 255),
                Color.FromArgb(255, 255, 255, 255)
            };
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, W, H), Color.Transparent, Color.White, 0f)) {
                br.InterpolationColors = cb;
                g.FillPolygon(br, body);
            }
            // Razor-sharp Football Club chevron edge rails & central aiming spine
            using (var pRail = new Pen(Color.FromArgb(230, 255, 255, 255), Math.Max(2.0f, H * 0.032f))) {
                g.DrawLine(pRail, W * 0.25f, cy, tipX - 2f, cy);
            }
            // Crisp dark micro-ticks along beam for precision distance gauge feel
            g.CompositingMode = CompositingMode.SourceCopy;
            using (var tr = new SolidBrush(Color.FromArgb(65, 255, 255, 255))) {
                for (int k = 1; k <= 3; k++) {
                    float tx = W * (0.28f + k * 0.18f);
                    g.FillRectangle(tr, tx, cy - headHalf * 0.85f, Math.Max(2f, W * 0.008f), headHalf * 1.7f);
                }
            }
            g.CompositingMode = CompositingMode.SourceOver;
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 8) NEW: Offside Flag Overhead Icon (64x64) — Razor-sharp Broadcast VAR / Football Club Checkered Linesman Flag!
    public static void MakeOffsideFlag(string outPng) {
        using (var bmp = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            var st = g.Save();
            g.TranslateTransform(32f, 34f);
            g.RotateTransform(45f);

            // Soft dark broadcast shadow behind pole & flag
            using (var pSh = new Pen(Color.FromArgb(145, 6, 8, 12), 5.5f)) {
                pSh.StartCap = LineCap.Round; pSh.EndCap = LineCap.Round;
                g.DrawLine(pSh, -11f, 22f, -11f, -20f);
            }
            using (var brSh = new SolidBrush(Color.FromArgb(140, 6, 8, 12))) {
                g.FillRectangle(brSh, -11f, -21f, 27f, 21f);
            }

            // Crisp 4-quadrant high-contrast Broadcast Crimson + Vivid Amber checkered cloth
            Color amber = Color.FromArgb(255, 255, 224, 27);
            Color red   = Color.FromArgb(255, 238, 43, 59);
            float fx = -10f, fy = -20f, fw = 24f, fh = 18f;
            using (var brA = new SolidBrush(amber))
            using (var brR = new SolidBrush(red)) {
                g.FillRectangle(brA, fx, fy, fw * 0.5f, fh * 0.5f);
                g.FillRectangle(brR, fx + fw * 0.5f, fy, fw * 0.5f, fh * 0.5f);
                g.FillRectangle(brR, fx, fy + fh * 0.5f, fw * 0.5f, fh * 0.5f);
                g.FillRectangle(brA, fx + fw * 0.5f, fy + fh * 0.5f, fw * 0.5f, fh * 0.5f);
            }
            using (var pOut = new Pen(Color.FromArgb(245, 255, 255, 255), 1.6f)) {
                g.DrawRectangle(pOut, fx, fy, fw, fh);
            }

            // Sleek silver pole + matte black handle grip
            using (var pPole = new Pen(Color.FromArgb(255, 216, 224, 234), 2.8f)) {
                pPole.StartCap = LineCap.Round; pPole.EndCap = LineCap.Round;
                g.DrawLine(pPole, -10.5f, 8f, -10.5f, -21f);
            }
            using (var pGrip = new Pen(Color.FromArgb(255, 22, 26, 32), 4.0f)) {
                pGrip.StartCap = LineCap.Round; pGrip.EndCap = LineCap.Round;
                g.DrawLine(pGrip, -10.5f, 21f, -10.5f, 7f);
            }
            g.Restore(st);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 9) NEW: Overhead Booked Card Badge (32x32) — Razor-sharp flat 90deg Football Club Card!
    public static void MakeOverheadCard(string outPng) {
        using (var bmp = new Bitmap(32, 32, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            using (var brSh = new SolidBrush(Color.FromArgb(140, 8, 10, 14))) g.FillRectangle(brSh, 7f, 4f, 19f, 26f);
            using (var brY = new SolidBrush(Color.FromArgb(255, 255, 224, 27))) g.FillRectangle(brY, 7.5f, 3.5f, 17f, 25f);
            using (var brHi = new SolidBrush(Color.FromArgb(90, 255, 255, 255))) g.FillRectangle(brHi, 7.5f, 3.5f, 17f, 3f);
            using (var pOut = new Pen(Color.FromArgb(220, 18, 22, 28), 1.5f)) g.DrawRectangle(pOut, 7.5f, 3.5f, 17f, 25f);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 10) NEW: Tactical Position Guide (256x256 RAW32 alpha) — Pure White segmented Football Club PlayStyle ring + sharp >> chevrons!
    public static void MakePositionGuide(string outPng) {
        using (var bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            // Outer sleek segmented ring (4 clean 72-degree arcs)
            using (var pOut = new Pen(Color.FromArgb(235, 255, 255, 255), 11f)) {
                g.DrawArc(pOut, 16f, 16f, 224f, 224f, 9f, 72f);
                g.DrawArc(pOut, 16f, 16f, 224f, 224f, 99f, 72f);
                g.DrawArc(pOut, 16f, 16f, 224f, 224f, 189f, 72f);
                g.DrawArc(pOut, 16f, 16f, 224f, 224f, 279f, 72f);
            }
            // Crisp continuous inner tactical ring
            using (var pIn = new Pen(Color.FromArgb(255, 255, 255, 255), 14f)) {
                g.DrawEllipse(pIn, 38f, 38f, 180f, 180f);
            }
            // Razor-sharp Football Club angular double chevron ">>" centered cleanly
            Action<float> drawChev = (ox) => {
                PointF[] pts = new PointF[] {
                    new PointF(ox,       84f),
                    new PointF(ox + 26f, 84f),
                    new PointF(ox + 58f, 128f),
                    new PointF(ox + 26f, 172f),
                    new PointF(ox,       172f),
                    new PointF(ox + 32f, 128f)
                };
                using (var br = new SolidBrush(Color.White)) g.FillPolygon(br, pts);
            };
            drawChev(66f);
            drawChev(128f);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 11) NEW: Tactical Support Area (256x256 DXT5) — Pure White crisp ring (exact vanilla center 128,174 r=58) + 0/1/2 sharp Football Club chevrons!
    public static void MakeSupportArea(string outPng, int chevronCount) {
        using (var bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            float cx = 128f, cy = 174f, r = 58f;
            using (var pRing = new Pen(Color.FromArgb(245, 255, 255, 255), 5.0f)) {
                g.DrawEllipse(pRing, cx - r, cy - r, r * 2f, r * 2f);
            }
            // Subtle 4 micro cardinal ticks on outer rim
            using (var pTick = new Pen(Color.FromArgb(190, 255, 255, 255), 3.2f)) {
                g.DrawLine(pTick, cx - r - 8f, cy, cx - r + 2f, cy);
                g.DrawLine(pTick, cx + r - 2f, cy, cx + r + 8f, cy);
                g.DrawLine(pTick, cx, cy + r - 2f, cx, cy + r + 8f);
            }
            // Crisp Football Club upward tactical chevrons above ring
            Action<float, int> drawUpChev = (topY, alpha) => {
                PointF[] pts = new PointF[] {
                    new PointF(cx,       topY),
                    new PointF(cx + 30f, topY + 26f),
                    new PointF(cx + 21f, topY + 34f),
                    new PointF(cx,       topY + 15f),
                    new PointF(cx - 21f, topY + 34f),
                    new PointF(cx - 30f, topY + 26f)
                };
                using (var br = new SolidBrush(Color.FromArgb(alpha, 255, 255, 255))) g.FillPolygon(br, pts);
            };
            if (chevronCount >= 1) drawUpChev(72f, 255);
            if (chevronCount >= 2) drawUpChev(38f, 215);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 12) cmnIconRankArrow.bin t0 (96x96 ARGB): Flat Razor-Sharp Football Club Rank/Form Chevrons
    public static void MakeRankArrows(string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var bmp = new Bitmap(96, 96, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            using (var pDn = new Pen(Color.FromArgb(255, 239, 54, 62), 5.5f)) {
                pDn.LineJoin = LineJoin.Miter;
                g.DrawLines(pDn, new PointF[] { new PointF(11f, 16f), new PointF(24f, 30f), new PointF(37f, 16f) });
            }
            using (var pUp = new Pen(volt, 5.5f)) {
                pUp.LineJoin = LineJoin.Miter;
                g.DrawLines(pUp, new PointF[] { new PointF(59f, 30f), new PointF(72f, 16f), new PointF(85f, 30f) });
            }
            using (var brSt = new SolidBrush(Color.FromArgb(255, 176, 190, 206))) {
                g.FillRectangle(brSt, 15f, 68f, 18f, 6f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 13) cmnPlayer.bin t0 (472x256 ARGB): 4 Ornate 3D Gold Jewel-Tone Shield Cards (FW Ruby, MF Emerald, DF Royal Blue, GK Obsidian-Gold) + 5 Metallic Tier Crests
    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static void RgbToHsv(float r, float g, float b, out float h, out float s, out float v) {
        r /= 255f; g /= 255f; b /= 255f;
        float mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)), d = mx - mn;
        v = mx; s = (mx > 1e-5f) ? (d / mx) : 0f;
        if (d < 1e-5f) h = 0f;
        else if (mx == r) h = 60f * (((g - b) / d) % 6f);
        else if (mx == g) h = 60f * (((b - r) / d) + 2f);
        else h = 60f * (((r - g) / d) + 4f);
        if (h < 0f) h += 360f;
    }

    static void HsvToRgb(float h, float s, float v, out float r, out float g, out float b) {
        h = ((h % 360f) + 360f) % 360f;
        float c = v * s, x = c * (1f - Math.Abs((h / 60f) % 2f - 1f)), m = v - c;
        float r1 = 0, g1 = 0, b1 = 0;
        if (h < 60f)       { r1 = c; g1 = x; b1 = 0; }
        else if (h < 120f) { r1 = x; g1 = c; b1 = 0; }
        else if (h < 180f) { r1 = 0; g1 = c; b1 = x; }
        else if (h < 240f) { r1 = 0; g1 = x; b1 = c; }
        else if (h < 300f) { r1 = x; g1 = 0; b1 = c; }
        else               { r1 = c; g1 = 0; b1 = x; }
        r = (r1 + m) * 255f; g = (g1 + m) * 255f; b = (b1 + m) * 255f;
    }

    static GraphicsPath BuildMiniCrestPath(float cx, float cy, float halfW, float halfH) {
        PointF[] pts = new PointF[] {
            new PointF(cx, cy - halfH),
            new PointF(cx + halfW, cy - halfH * 0.56f),
            new PointF(cx + halfW * 0.86f, cy + halfH * 0.36f),
            new PointF(cx, cy + halfH),
            new PointF(cx - halfW * 0.86f, cy + halfH * 0.36f),
            new PointF(cx - halfW, cy - halfH * 0.56f)
        };
        var gp = new GraphicsPath();
        gp.AddPolygon(pts);
        return gp;
    }

    static Bitmap BuildJewelVariant(Bitmap masterClean, int mode) {
        // mode: 0=FW Ruby Crimson, 1=MF Imperial Emerald, 2=DF Royal Sapphire (original), 3=GK Obsidian Onyx-Gold
        int W = masterClean.Width, H = masterClean.Height;
        Bitmap dst = new Bitmap(W, H, PixelFormat.Format32bppPArgb);
        try {
            using (var g = Graphics.FromImage(dst)) {
                g.CompositingMode = CompositingMode.SourceCopy;
                g.DrawImage(masterClean, 0, 0, W, H);
            }
            // Work in straight ARGB for accurate selective HSV blue-channel tinting (preserving 100% of 3D Gold frame & prism!)
            using (Bitmap straight = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
                using (var g = Graphics.FromImage(straight)) {
                    g.CompositingMode = CompositingMode.SourceCopy;
                    g.DrawImage(masterClean, 0, 0, W, H);
                }

                if (mode != 2) {
                    var bd = straight.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                    try {
                        byte[] px = new byte[W * H * 4];
                        Marshal.Copy(bd.Scan0, px, 0, px.Length);
                        for (int i = 0; i < px.Length; i += 4) {
                            byte a = px[i + 3];
                            if (a == 0) continue;
                            float b = px[i], g = px[i + 1], r = px[i + 2];
                            float h, s, v;
                            RgbToHsv(r, g, b, out h, out s, out v);

                            float wh = 0f;
                            if (h >= 178f && h <= 278f) {
                                if (h < 198f) wh = (h - 178f) / 20f;
                                else if (h > 258f) wh = (278f - h) / 20f;
                                else wh = 1f;
                            }
                            float ws = Math.Max(0f, Math.Min(1f, (s - 0.10f) / 0.14f));
                            float wb = Math.Max(0f, Math.Min(1f, ((b - r) - 4f) / 18f));
                            float w = wh * ws * wb;
                            if (w > 0.001f) {
                                float nr, ng, nb;
                                if (mode == 0) {
                                    float th = 352f + (h - 225f) * 0.16f;
                                    HsvToRgb(th, Math.Min(1f, s * 0.96f), Math.Min(1f, v * 0.94f), out nr, out ng, out nb);
                                } else if (mode == 1) {
                                    float th = 148f + (h - 225f) * 0.22f;
                                    HsvToRgb(th, Math.Min(1f, s * 0.94f), Math.Min(1f, v * 0.88f), out nr, out ng, out nb);
                                } else {
                                    float th = 38f;
                                    HsvToRgb(th, s * 0.26f, v * 0.44f, out nr, out ng, out nb);
                                }
                                px[i + 2] = Clamp(r * (1f - w) + nr * w);
                                px[i + 1] = Clamp(g * (1f - w) + ng * w);
                                px[i]     = Clamp(b * (1f - w) + nb * w);
                            }
                        }
                        Marshal.Copy(px, 0, bd.Scan0, px.Length);
                    } finally {
                        straight.UnlockBits(bd);
                    }
                }

                using (var g = HQ(straight)) {
                    using (var brCol = new LinearGradientBrush(new RectangleF(160f, 80f, 178f, 470f),
                        Color.FromArgb(128, 5, 7, 12), Color.FromArgb(0, 5, 7, 12), 0f)) {
                        g.FillRectangle(brCol, 160f, 80f, 178f, 470f);
                    }
                    using (var brDiv = new LinearGradientBrush(new RectangleF(182f, 279f, 122f, 7f),
                        Color.FromArgb(245, 255, 224, 126), Color.FromArgb(40, 212, 160, 44), 0f)) {
                        g.FillRectangle(brDiv, 182f, 279f, 122f, 7f);
                    }
                    using (var brHi = new SolidBrush(Color.FromArgb(190, 255, 248, 214))) {
                        g.FillRectangle(brHi, 192f, 280.5f, 84f, 3f);
                    }
                }

                // Convert to premultiplied PArgb for razor-sharp, zero-halo bicubic downsampling into 128x128!
                using (var g = Graphics.FromImage(dst)) {
                    g.CompositingMode = CompositingMode.SourceCopy;
                    g.DrawImage(straight, 0, 0, W, H);
                }
            }
            return dst;
        } catch {
            dst.Dispose();
            throw;
        }
    }

    public static void MakeCmnPlayer(string masterCardPng, string outPng, string accentVoltHex) {
        Color volt = Hex(255, accentVoltHex);
        using (var rawMaster = new Bitmap(masterCardPng))
        using (var masterClean = new Bitmap(rawMaster.Width, rawMaster.Height, PixelFormat.Format32bppArgb))
        using (var bmp = new Bitmap(472, 256, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            // Prepare clean 762x762 master: seamlessly rebrand top tiny TOTY crest (356..406, 33..83) -> gold Football Club triangle shield!
            using (var gm = HQ(masterClean)) {
                gm.CompositingMode = CompositingMode.SourceCopy;
                gm.DrawImage(rawMaster, 0, 0, rawMaster.Width, rawMaster.Height);
                gm.CompositingMode = CompositingMode.SourceOver;

                using (var shTop = BuildMiniCrestPath(381f, 57f, 22f, 24f)) {
                    using (var brBg = new LinearGradientBrush(new RectangleF(358, 32, 46, 50),
                        Color.FromArgb(255, 16, 44, 148), Color.FromArgb(255, 7, 20, 82), 90f)) {
                        gm.FillPath(brBg, shTop);
                    }
                    using (var pGold = new Pen(Color.FromArgb(245, 244, 208, 108), 3.6f)) {
                        pGold.LineJoin = LineJoin.Miter;
                        gm.DrawPath(pGold, shTop);
                    }
                }
                PointF[] topTri = new PointF[] {
                    new PointF(369.5f, 48.5f), new PointF(392.5f, 48.5f), new PointF(381f, 68.5f)
                };
                using (var pTri = new Pen(Color.FromArgb(250, 255, 228, 138), 3.6f)) {
                    pTri.LineJoin = LineJoin.Miter;
                    gm.DrawPolygon(pTri, topTri);
                }
            }

            g.Clear(Color.Transparent);

            // Render 4 Ornate 3D Gold Jewel-Tone Shield Cards into the 4 128x128 quadrants (crop 58..704 x 2..762 -> dest 7..121 x 1..127)
            int[,] quads = new int[,] { { 0, 0 }, { 128, 0 }, { 0, 128 }, { 128, 128 } };
            Rectangle srcCrop = new Rectangle(58, 2, 646, 760);
            for (int m = 0; m < 4; m++) {
                using (var variant = BuildJewelVariant(masterClean, m)) {
                    g.DrawImage(variant, new Rectangle(quads[m, 0] + 7, quads[m, 1] + 1, 114, 126), srcCrop, GraphicsUnit.Pixel);
                }
            }

            // 5 Sleek Gold-Trimmed Angular Metallic Football Club Tier Crests (22.4x25.2 centered inside 54x54 UV slots -> cleanly inside gold inner frame!)
            // UV slots: Black/Icon (283,27), Gold (337,27), Silver (391,27), Bronze (445,27), White (283,81)
            int[,] centers = new int[,] { { 283, 27 }, { 337, 27 }, { 391, 27 }, { 445, 27 }, { 283, 81 } };
            Color[] tierTop = new Color[] {
                Color.FromArgb(255, 22, 26, 36),    // Black / Icon Tier
                Color.FromArgb(255, 255, 226, 102), // Gold Tier
                Color.FromArgb(255, 238, 244, 250), // Silver Tier
                Color.FromArgb(255, 230, 154, 100), // Bronze Tier
                Color.FromArgb(255, 250, 252, 255)  // White Tier
            };
            Color[] tierBot = new Color[] {
                Color.FromArgb(255, 8, 10, 15),
                Color.FromArgb(255, 158, 110, 18),
                Color.FromArgb(255, 118, 130, 146),
                Color.FromArgb(255, 116, 62, 32),
                Color.FromArgb(255, 194, 204, 218)
            };
            Color[] tierRim = new Color[] {
                Color.FromArgb(255, 255, 218, 96),  // Liquid Gold Icon rim!
                Color.FromArgb(255, 255, 244, 180),
                Color.FromArgb(255, 255, 255, 255),
                Color.FromArgb(255, 255, 204, 162),
                Color.FromArgb(255, 36, 48, 64)
            };
            Color[] triCol = new Color[] {
                volt,
                Color.FromArgb(255, 24, 18, 8),
                Color.FromArgb(255, 18, 24, 34),
                Color.FromArgb(255, 28, 14, 8),
                Color.FromArgb(255, 16, 22, 32)
            };
            for (int i = 0; i < 5; i++) {
                float cx = centers[i, 0], cy = centers[i, 1];
                using (var shS = BuildMiniCrestPath(cx, cy + 1.0f, 11.8f, 13.2f))
                using (var brS = new SolidBrush(Color.FromArgb(145, 4, 6, 10))) g.FillPath(brS, shS);

                using (var sh = BuildMiniCrestPath(cx, cy, 11.2f, 12.6f))
                using (var shIn = BuildMiniCrestPath(cx, cy, 8.9f, 10.1f)) {
                    using (var brB = new LinearGradientBrush(new RectangleF(cx - 12, cy - 13, 24, 26), tierTop[i], tierBot[i], 125f)) g.FillPath(brB, sh);
                    using (var pRim = new Pen(tierRim[i], 1.7f)) { pRim.LineJoin = LineJoin.Miter; g.DrawPath(pRim, sh); }
                    using (var pIn = new Pen(Color.FromArgb(115, 255, 255, 255), 0.75f)) { pIn.LineJoin = LineJoin.Miter; g.DrawPath(pIn, shIn); }
                }
                PointF[] tri = new PointF[] {
                    new PointF(cx - 5.0f, cy - 3.2f),
                    new PointF(cx + 5.0f, cy - 3.2f),
                    new PointF(cx, cy + 5.2f)
                };
                using (var pT = new Pen(triCol[i], 1.7f)) { pT.LineJoin = LineJoin.Miter; g.DrawPolygon(pT, tri); }
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme   = Get-ModThemeConfig -ModRoot $modRoot
$voltHex = $theme.colors.accentVolt
$bRoot   = Join-Path $modRoot 'workspace\vanilla_backup\matchday_overhaul'
$liveDir = Join-Path $modRoot 'workspace\staging'
$outDir  = Join-Path $modRoot 'assets\matchday_pkgB'
$tmpDir  = Join-Path ([IO.Path]::GetTempPath()) ("pes2017_pkgB_" + [Guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Force -Path $outDir, $tmpDir | Out-Null

Write-Host "Generating Package B (22 On-Pitch 3D HUD DDS + Rank Arrows + Player Cards, theme=$($theme.preset))..." -ForegroundColor Cyan

try {
    $pngPower    = Join-Path $tmpDir 'd2_power_gauge.png'
    $pngPwrMask  = Join-Path $tmpDir 'd2_power_mask.png'
    $pngStamina  = Join-Path $tmpDir 'd2_stamina_gauge.png'
    $pngStaMask  = Join-Path $tmpDir 'd2_stamina_mask.png'
    $pngFk       = Join-Path $tmpDir 'd2_fk.png'
    $pngPk       = Join-Path $tmpDir 'd2_pk.png'
    $pngTarget   = Join-Path $tmpDir 'd2_target.png'
    $pngOff1     = Join-Path $tmpDir 'd2_offside_line_001.png'
    $pngOff2     = Join-Path $tmpDir 'd2_offside_line_002.png'
    $pngManPass  = Join-Path $tmpDir 'd2_manual_pass.png'
    $pngManCurs  = Join-Path $tmpDir 'd2_manual_cursor.png'
    $pngOffFlag  = Join-Path $tmpDir 'd2_offside_flag.png'
    $pngCard     = Join-Path $tmpDir 'd2_card.png'
    $pngPosGuide = Join-Path $tmpDir 'd2_pos_guide.png'
    $pngSup0     = Join-Path $tmpDir 'd2_support_0.png'
    $pngSup1     = Join-Path $tmpDir 'd2_support_1.png'
    $pngSup2     = Join-Path $tmpDir 'd2_support_2.png'
    $pngRank     = Join-Path $outDir 'cmnIconRankArrow_t0_fc.png'
    $pngPlayer   = Join-Path $outDir 'cmnPlayer_t0_fc.png'

    [FcHudPkgB]::MakePowerGauge($pngPower, $voltHex)
    [FcHudPkgB]::MakeGaugeMask($pngPwrMask, $true)
    [FcHudPkgB]::MakeStaminaGauge($pngStamina)
    [FcHudPkgB]::MakeGaugeMask($pngStaMask, $false)
    [FcHudPkgB]::MakeFkGuide($pngFk, $voltHex)
    [FcHudPkgB]::MakePkReticle($pngPk, $voltHex)
    [FcHudPkgB]::MakeTargetRing($pngTarget, $voltHex)
    [FcHudPkgB]::MakeOffsideLine($pngOff1, 32, 256, $voltHex)
    [FcHudPkgB]::MakeOffsideLine($pngOff2, 128, 256, $voltHex)
    [FcHudPkgB]::MakeManualArrow($pngManPass, 256, 64)
    [FcHudPkgB]::MakeManualArrow($pngManCurs, 1024, 128)
    [FcHudPkgB]::MakeOffsideFlag($pngOffFlag)
    [FcHudPkgB]::MakeOverheadCard($pngCard)
    [FcHudPkgB]::MakePositionGuide($pngPosGuide)
    [FcHudPkgB]::MakeSupportArea($pngSup0, 0)
    [FcHudPkgB]::MakeSupportArea($pngSup1, 1)
    [FcHudPkgB]::MakeSupportArea($pngSup2, 2)
    [FcHudPkgB]::MakeRankArrows($pngRank, $voltHex)

    # Build 4 Ornate 3D Gold Jewel-Tone Shield Cards from assets\player_card_master.png
    $masterCardPng = Join-Path $modRoot 'assets\player_card_master.png'
    if (-not (Test-Path -LiteralPath $masterCardPng)) {
        throw "Master player card PNG tidak ditemukan: $masterCardPng"
    }
    [FcHudPkgB]::MakeCmnPlayer($masterCardPng, $pngPlayer, $voltHex)

    # Keep vanilla player overhead cursors untouched
    foreach ($cursDir in @('common\render\model\game2d\d2_cursor_a', 'common\render\model\game2d\d2_cursor_c')) {
        $fullCurs = Join-Path $liveDir $cursDir
        if (Test-Path $fullCurs) { Remove-Item -Recurse -Force $fullCurs }
    }

    $ddsMap = @(
        @{ rel='common\render\model\game2d\d2_power_gauge\d2_power_gauge_alp_nomip.dds';      png=$pngPower },
        @{ rel='common\render\model\game2d\d2_power_gauge\d2_power_gauge2_alp_nomip.dds';     png=$pngPower },
        @{ rel='common\render\model\game2d\d2_power_gauge\mask.dds';                          png=$pngPwrMask },
        @{ rel='common\render\model\game2d\d2_power_gauge2\d2_power_gauge2_alp_nomip.dds';    png=$pngPower },
        @{ rel='common\render\model\game2d\d2_power_gauge2\mask.dds';                         png=$pngPwrMask },
        @{ rel='common\render\model\game2d\d2_stamina_gauge\d2_stamina_gauge_alp_nomip.dds';  png=$pngStamina },
        @{ rel='common\render\model\game2d\d2_stamina_gauge\mask.dds';                        png=$pngStaMask },
        @{ rel='common\render\model\game2d\d2_fk\d2_fk_alp_nomip.dds';                        png=$pngFk },
        @{ rel='common\render\model\game2d\d2_pk\d2_pk_alp_nomip.dds';                        png=$pngPk },
        @{ rel='common\render\model\game2d\d2_target\d2_target_alp_nomip.dds';                png=$pngTarget },
        @{ rel='common\render\model\game2d\d2_offside_line\d2_offside_line_001_alp_nomip.dds'; png=$pngOff1 },
        @{ rel='common\render\model\game2d\d2_offside_line\d2_offside_line_002_alp_nomip.dds'; png=$pngOff2 },
        @{ rel='common\render\model\game2d\d2_manual_pass\d2_manual_pass_alp_nomip.dds';      png=$pngManPass },
        @{ rel='common\render\model\game2d\d2_manual_cursor\d2_munual_cursor_alp_nomip.dds';  png=$pngManCurs },
        @{ rel='common\render\model\game2d\d2_offside\d2_offside_alp_nomip.dds';              png=$pngOffFlag },
        @{ rel='common\render\model\game2d\d2_card\d2_card_alp_nomip.dds';                    png=$pngCard },
        @{ rel='common\render\model\game2d\d2_pos_guide\d2_guide_pos_alp_nomip.dds';          png=$pngPosGuide },
        @{ rel='common\render\model\game2d\d2_pos_guide_d1\d2_guide_pos_alp_nomip.dds';       png=$pngPosGuide },
        @{ rel='common\render\model\game2d\d2_pos_guide_d2\d2_guide_pos_alp_nomip.dds';       png=$pngPosGuide },
        @{ rel='common\render\model\game2d\d2_support_area\d2_support_area.dds';              png=$pngSup2 },
        @{ rel='common\render\model\game2d\d2_support_area\d2_support_area_0.dds';            png=$pngSup0 },
        @{ rel='common\render\model\game2d\d2_support_area\d2_support_area_1.dds';            png=$pngSup1 }
    )

    foreach ($m in $ddsMap) {
        $orig = Join-Path $bRoot $m.rel
        $dest = Join-Path $liveDir $m.rel
        [Pes2017DdsCompiler]::CompileFromOriginal($orig, $m.png, $dest)
        Write-Host "  [DDS OK] $($m.rel)" -ForegroundColor Green
    }
} finally {
    if (Test-Path $tmpDir) { Remove-Item -Recurse -Force $tmpDir }
}

Write-Host "Package B complete (22 HUD DDS compiled + vanilla player cursor preserved + 2 TXP2 PNG masters ready)!" -ForegroundColor Green
