<#
  PES 2017 - Football Club Dark Silver ESRB "E - EVERYONE" Rating Splash Generator
  Generates:
    - assets\esrb_rating_e_dark_v2.png  (1920x1080 matching konami_intro_dark_silver_v2.png aesthetic)
    - assets\esrb_rating_e_intro.mp4    (1280x720 30fps, 3.5s with smooth 0.45s fade-in & 0.55s fade-out for WEPES_CI.usm)
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not ([System.Management.Automation.PSTypeName]'EsrbRatingSplashBuilder').Type) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;

public static class EsrbRatingSplashBuilder {
    public static void Build(string outPngPath) {
        const int W = 1920, H = 1080;
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;

            // 1. Deep Obsidian radial studio backdrop (exact match with konami_intro_dark_silver_v2.png)
            g.Clear(Color.FromArgb(255, 8, 10, 14));
            using (GraphicsPath bgOval = new GraphicsPath()) {
                bgOval.AddEllipse(-240, -180, W + 480, H + 360);
                using (PathGradientBrush pgb = new PathGradientBrush(bgOval)) {
                    pgb.CenterColor = Color.FromArgb(255, 22, 27, 35);
                    pgb.SurroundColors = new Color[] { Color.FromArgb(255, 7, 9, 13) };
                    g.FillRectangle(pgb, 0, 0, W, H);
                }
            }

            // 2. Centered Authentic ESRB "EVERYONE (E)" Rating Card + Companion Rating Notice Box
            // Layout: crisp white outer container matching official ESRB black/white graphic standards,
            // scaled tastefully for 1920x1080 with generous dark studio breathing room.
            float cardH = 310f;
            float leftW = 216f;
            float rightW = 474f;
            float gap = 0f;
            float totalW = leftW + gap + rightW;
            float startX = (W - totalW) / 2f;
            float startY = (H - cardH) / 2f - 28f;

            // Subtle soft drop shadow beneath rating card
            for (int s = 14; s >= 2; s -= 2) {
                using (SolidBrush sh = new SolidBrush(Color.FromArgb(14, 0, 0, 0))) {
                    g.FillRectangle(sh, startX - s, startY - s + 8, totalW + s * 2, cardH + s * 2);
                }
            }

            // Outer white frame (6px crisp margin around both left ESRB badge & right notice box)
            float pad = 7f;
            using (SolidBrush whiteBr = new SolidBrush(Color.FromArgb(255, 246, 248, 250)))
            using (SolidBrush blackBr = new SolidBrush(Color.FromArgb(255, 11, 13, 17)))
            using (Pen blackPen = new Pen(Color.FromArgb(255, 11, 13, 17), 5f)) {
                // Full white outer backing
                g.FillRectangle(whiteBr, startX, startY, totalW, cardH);

                // Left box inner area (ESRB "E" badge)
                float lx = startX + pad;
                float ly = startY + pad;
                float lw = leftW - pad * 1.5f;
                float lh = cardH - pad * 2f;

                // Black border around left ESRB badge
                g.FillRectangle(blackBr, lx, ly, lw, lh);

                // Top header bar: "EVERYONE" (white bold text on black bar)
                float topBarH = 48f;
                float botBarH = 52f;
                float midY = ly + topBarH;
                float midH = lh - topBarH - botBarH;

                using (Font fTop = new Font("Bahnschrift", 25f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString("EVERYONE", fTop, whiteBr, new RectangleF(lx, ly + 2f, lw, topBarH), sfC);
                }

                // Middle white field for iconic tilted bold "E"
                float inPad = 5f;
                RectangleF midRect = new RectangleF(lx + inPad, midY, lw - inPad * 2f, midH);
                g.FillRectangle(whiteBr, midRect);

                // Draw crisp iconic ESRB tilted bold "E" as a single non-overlapping 12-vertex solid polygon
                GraphicsState st = g.Save();
                g.SetClip(midRect);
                g.TranslateTransform(midRect.X + midRect.Width * 0.50f, midRect.Y + midRect.Height * 0.51f);
                g.RotateTransform(-14.5f);
                float ew = 112f, eh = 142f, stem = 34f, bar = 27f;
                float x0 = -ew / 2f, x1 = x0 + stem, xMid = x0 + ew * 0.88f, x2 = x0 + ew;
                float y0 = -eh / 2f, y1 = y0 + bar, y2 = -bar / 2f, y3 = bar / 2f, y4 = eh / 2f - bar, y5 = eh / 2f;
                PointF[] ePoly = new PointF[] {
                    new PointF(x0, y0), new PointF(x2, y0), new PointF(x2, y1), new PointF(x1, y1),
                    new PointF(x1, y2), new PointF(xMid, y2), new PointF(xMid, y3), new PointF(x1, y3),
                    new PointF(x1, y4), new PointF(x2, y4), new PointF(x2, y5), new PointF(x0, y5)
                };
                g.FillPolygon(blackBr, ePoly);
                g.Restore(st);

                // Bottom white bar inside left badge: "CONTENT RATED BY" + bold "ESRB"
                float by = midY + midH + 5f;
                float bh = botBarH - 10f;
                g.FillRectangle(whiteBr, lx + inPad, by, lw - inPad * 2f, bh);
                using (Font fMicro = new Font("Arial", 10.5f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (Font fEsrb  = new Font("Bahnschrift", 24f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString("CONTENT RATED BY", fMicro, blackBr, new RectangleF(lx + inPad, by + 1f, lw - inPad * 2f, 15f), sfC);
                    g.DrawString("ESRB", fEsrb, blackBr, new RectangleF(lx + inPad, by + 14f, lw - inPad * 2f, bh - 12f), sfC);
                }

                // Right companion notice box (clean official ESRB white panel with crisp black border)
                float rx = lx + lw + 5f;
                float ry = ly;
                float rw = (startX + totalW - pad) - rx;
                float rh = lh;
                g.FillRectangle(blackBr, rx, ry, rw, rh);
                g.FillRectangle(whiteBr, rx + 5f, ry + 5f, rw - 10f, rh - 10f);

                // Top divider inside right box: clean rating descriptor area + bottom online notice
                float splitY = ry + rh * 0.54f;
                using (Pen divPen = new Pen(Color.FromArgb(255, 32, 36, 42), 2.5f)) {
                    g.DrawLine(divPen, rx + 26f, splitY, rx + rw - 26f, splitY);
                }
                using (Font fMain = new Font("Bahnschrift", 34f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (Font fSub  = new Font("Bahnschrift", 22f, FontStyle.Regular, GraphicsUnit.Pixel))
                using (SolidBrush slateBr = new SolidBrush(Color.FromArgb(255, 35, 40, 48)))
                using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString("ESRB RATING: EVERYONE", fMain, blackBr, new RectangleF(rx + 18f, ry + 26f, rw - 36f, splitY - ry - 44f), sfC);
                    g.DrawString("Online Interactions Not Rated\nby the ESRB", fSub, slateBr, new RectangleF(rx + 22f, splitY + 12f, rw - 44f, (ry + rh - 18f) - splitY), sfC);
                }
            }

            // 3. Subtle brushed-silver footer caption matching konami_intro_dark_silver_v2.png typography
            using (Font fFoot = new Font("Bahnschrift", 19f, FontStyle.Regular, GraphicsUnit.Pixel))
            using (SolidBrush footBr = new SolidBrush(Color.FromArgb(165, 185, 198, 212)))
            using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("SUITABLE  FOR  ALL  AGES    |    WWW.ESRB.ORG", fFoot, footBr, new RectangleF(0, startY + cardH + 46f, W, 36f), sfC);
            }

            bmp.Save(outPngPath, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$desDir  = Join-Path $modRoot 'assets'
$pngOut  = Join-Path $desDir  'esrb_rating_e_dark_v2.png'
$mp4Out  = Join-Path $desDir  'esrb_rating_e_intro.mp4'

[EsrbRatingSplashBuilder]::Build($pngOut)
Write-Output "Generated ESRB Rating E dark splash PNG: $pngOut"

# Render smooth 3.5-second 1280x720 30fps MP4 (0.45s fade-in -> 2.5s hold -> 0.55s fade-out) for WEPES_CI.usm
$ff = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ff) { $ff = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffmpeg.exe' }
if (-not (Test-Path -LiteralPath $ff)) { throw "FFmpeg tidak ditemukan di PATH maupun WinGet Links." }
& $ff -y -v error -loop 1 -framerate 30 -t 3.5 -i $pngOut `
  -vf "scale=1280:720:flags=lanczos,fade=t=in:st=0:d=0.45,fade=t=out:st=2.95:d=0.55,format=yuv420p" `
  -c:v libx264 -crf 14 -pix_fmt yuv420p -an $mp4Out
if ($LASTEXITCODE -ne 0) { throw "FFmpeg failed generating $mp4Out" }
Write-Output "Generated ESRB Rating E 3.5s intro video: $mp4Out"
