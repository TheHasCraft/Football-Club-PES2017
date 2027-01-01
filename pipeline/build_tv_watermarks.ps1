<#
  PES 2017 - Authentic Broadcast TV Watermark Master Generator (assets\tv_watermarks\*.png)
  Generates 6 crisp, high-resolution, transparent broadcast TV DOG (Digital On-Screen Graphic) PNGs
  shared 1:1 by BOTH:
    - pipeline\compose_fc_broadcast_pkgA.ps1  (in-game game2dPes.bin TXP2 texture 0)
    - FootballClubStudio.Core\Services\InGamePreviewRenderer.cs  (Studio live 16:9 preview)

  Outputs in assets\tv_watermarks\:
    - indosiar.png   (Authentic Indosiar rainbow globe + rounded white broadcast badge)
    - bein.png       (Authentic beIN SPORTS purple organic badge + crisp white SPORTS + LIVE)
    - espn.png       (Authentic ESPN sliced-italic broadcast wordmark + LIVE)
    - skysports.png  (Authentic Sky Sports blue/crimson rounded broadcast pill + LIVE)
    - tntsports.png  (Authentic TNT SPORTS magenta/violet broadcast lockup + LIVE)
    - dazn.png       (Authentic DAZN stacked DA/ZN square broadcast emblem + LIVE)
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression

if (-not ([System.Management.Automation.PSTypeName]'FcTvWatermarkBuilder').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class FcTvWatermarkBuilder {
    static Graphics HQ(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAlias;
        g.CompositingQuality = CompositingQuality.HighQuality;
        return g;
    }

    static GraphicsPath RoundedRect(RectangleF r, float tl, float tr, float br, float bl) {
        var gp = new GraphicsPath();
        float dTL = tl * 2f, dTR = tr * 2f, dBR = br * 2f, dBL = bl * 2f;
        if (tl > 0.1f) gp.AddArc(r.Left, r.Top, dTL, dTL, 180, 90); else gp.AddLine(r.Left, r.Top, r.Left, r.Top);
        if (tr > 0.1f) gp.AddArc(r.Right - dTR, r.Top, dTR, dTR, 270, 90); else gp.AddLine(r.Right, r.Top, r.Right, r.Top);
        if (br > 0.1f) gp.AddArc(r.Right - dBR, r.Bottom - dBR, dBR, dBR, 0, 90); else gp.AddLine(r.Right, r.Bottom, r.Right, r.Bottom);
        if (bl > 0.1f) gp.AddArc(r.Left, r.Bottom - dBL, dBL, dBL, 90, 90); else gp.AddLine(r.Left, r.Bottom, r.Left, r.Bottom);
        gp.CloseFigure();
        return gp;
    }

    static void DrawSoftShadow(Graphics g, Bitmap src, float dx, float dy, float opacity) {
        using (var ia = new ImageAttributes()) {
            var cm = new ColorMatrix(new float[][] {
                new float[] {0,0,0,0,0},
                new float[] {0,0,0,0,0},
                new float[] {0,0,0,0,0},
                new float[] {0,0,0,opacity,0},
                new float[] {0,0,0,0,1}
            });
            ia.SetColorMatrix(cm);
            g.DrawImage(src, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), src.Width, src.Height),
                        0, 0, src.Width, src.Height, GraphicsUnit.Pixel, ia);
        }
    }

    static Bitmap TrimAndPad(Bitmap src, int padX, int padY) {
        int W = src.Width, H = src.Height;
        var bd = src.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] px = new byte[W * H * 4];
        Marshal.Copy(bd.Scan0, px, 0, px.Length);
        src.UnlockBits(bd);
        int minX = W, maxX = -1, minY = H, maxY = -1;
        for (int y = 0; y < H; y++) {
            int ro = y * W * 4;
            for (int x = 0; x < W; x++) {
                if (px[ro + x * 4 + 3] > 6) {
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
            }
        }
        if (maxX < minX || maxY < minY) return (Bitmap)src.Clone();
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        var dst = new Bitmap(cw + padX * 2, ch + padY * 2, PixelFormat.Format32bppArgb);
        using (var g = HQ(dst)) {
            g.Clear(Color.Transparent);
            g.DrawImage(src, new Rectangle(padX, padY, cw, ch), minX, minY, cw, ch, GraphicsUnit.Pixel);
        }
        return dst;
    }

    static Bitmap WithBroadcastShadow(Bitmap fg, int pad = 8) {
        var outBmp = new Bitmap(fg.Width + pad * 2, fg.Height + pad * 2, PixelFormat.Format32bppArgb);
        using (var g = HQ(outBmp)) {
            g.Clear(Color.Transparent);
            DrawSoftShadow(g, fg, pad + 3.5f, pad + 4.5f, 0.28f);
            DrawSoftShadow(g, fg, pad + 2.0f, pad + 2.5f, 0.45f);
            g.DrawImage(fg, pad, pad, fg.Width, fg.Height);
        }
        return TrimAndPad(outBmp, 4, 4);
    }

    // 1) AUTHENTIC INDOSIAR BROADCAST WATERMARK
    //    Iconic rounded white broadcast badge with Indosiar red/green/blue curved rainbow globe + bold navy INDOSIAR bar
    public static void BuildIndosiar(string outPng, string slGame2dBinPath) {
        // First try extracting the genuine pixel-authentic Indosiar badge from our bundled Super League scoreboard bin!
        if (!string.IsNullOrEmpty(slGame2dBinPath) && File.Exists(slGame2dBinPath)) {
            try {
                byte[] pk = File.ReadAllBytes(slGame2dBinPath);
                byte[] raw = pk;
                if (pk.Length >= 16 && pk[3]=='W' && pk[4]=='E' && pk[5]=='S' && pk[6]=='Y' && pk[7]=='S') {
                    int csz = (int)(pk[8]|(pk[9]<<8)|(pk[10]<<16)|(pk[11]<<24));
                    using (var ms = new MemoryStream(pk, 18, csz - 2))
                    using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
                    using (var o = new MemoryStream()) { ds.CopyTo(o); raw = o.ToArray(); }
                }
                int txp = -1;
                for (int i = 0; i < raw.Length - 4; i++)
                    if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
                if (txp >= 0) {
                    int tbl = txp + (int)(((uint)raw[txp+0x1c]<<24)|((uint)raw[txp+0x1d]<<16)|((uint)raw[txp+0x1e]<<8)|raw[txp+0x1f]);
                    int off = (int)(((uint)raw[tbl+8]<<24)|((uint)raw[tbl+9]<<16)|((uint)raw[tbl+10]<<8)|raw[tbl+11]);
                    int un = (int)(((uint)raw[txp+off]<<24)|((uint)raw[txp+off+1]<<16)|((uint)raw[txp+off+2]<<8)|raw[txp+off+3]);
                    int cp = (int)(((uint)raw[txp+off+4]<<24)|((uint)raw[txp+off+5]<<16)|((uint)raw[txp+off+6]<<8)|raw[txp+off+7]);
                    byte[] tx = new byte[un], ring = new byte[4096];
                    int r = 0xFEE, ip = txp + off + 8, ipEnd = ip + cp, op = 0, flags = 0, bits = 0;
                    while (op < un && ip < ipEnd) {
                        if (bits == 0) { flags = raw[ip++]; bits = 8; }
                        if ((flags & 1) != 0) { byte b = raw[ip++]; tx[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
                        else {
                            if (ip + 1 >= ipEnd) break;
                            int b1 = raw[ip++], b2 = raw[ip++], pos = b1 | ((b2 & 0xF0) << 4), len = (b2 & 0x0F) + 3;
                            for (int k = 0; k < len && op < un; k++) { byte b = ring[(pos + k) & 0xFFF]; tx[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
                        }
                        flags >>= 1; bits--;
                    }
                    int W = (tx[16]<<8)|tx[17], H = (tx[18]<<8)|tx[19];
                    if (W == 2500 && H == 1200) {
                        // Extract exact Indosiar badge region (2141..2291 x 171..288 = 151x118)
                        int bx = 2141, by = 171, bw = 151, bh = 118;
                        using (var badge = new Bitmap(bw, bh, PixelFormat.Format32bppArgb)) {
                            byte[] bgra = new byte[bw * bh * 4];
                            for (int y = 0; y < bh; y++) {
                                for (int x = 0; x < bw; x++) {
                                    int s = 64 + ((by + y) * W + (bx + x)) * 4;
                                    int d = (y * bw + x) * 4;
                                    bgra[d+3] = tx[s]; bgra[d+2] = tx[s+1]; bgra[d+1] = tx[s+2]; bgra[d] = tx[s+3];
                                }
                            }
                            var bd = badge.LockBits(new Rectangle(0, 0, bw, bh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                            Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
                            badge.UnlockBits(bd);

                            // Cleanly upscale 1.4x with broadcast shadow & crisp rounded finish
                            using (var fg = new Bitmap(220, 172, PixelFormat.Format32bppArgb))
                            using (var g = HQ(fg)) {
                                g.Clear(Color.Transparent);
                                g.DrawImage(badge, new Rectangle(4, 4, 212, 164), 0, 0, bw, bh, GraphicsUnit.Pixel);
                                using (var final = WithBroadcastShadow(fg, 8)) {
                                    Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                                    final.Save(outPng, ImageFormat.Png);
                                    return;
                                }
                            }
                        }
                    }
                }
            } catch { /* fall through to high-res vector Indosiar */ }
        }

        // Vector fallback: exact Indosiar rainbow globe inside crisp rounded white badge
        using (var fg = new Bitmap(230, 176, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);
            using (var card = RoundedRect(new RectangleF(6, 6, 218, 164), 28, 28, 28, 28))
            using (var brW = new SolidBrush(Color.FromArgb(248, 252, 253, 255))) {
                g.FillPath(brW, card);
            }
            RectangleF globe = new RectangleF(48, 18, 134, 134);
            using (var gpGlobe = new GraphicsPath()) {
                gpGlobe.AddEllipse(globe);
                g.SetClip(gpGlobe);
                using (var brRed = new LinearGradientBrush(new RectangleF(48, 18, 134, 46), Color.FromArgb(255, 224, 22, 34), Color.FromArgb(255, 176, 14, 24), 90f))
                    g.FillRectangle(brRed, 44, 16, 142, 48);
                using (var brGrn = new LinearGradientBrush(new RectangleF(48, 66, 134, 44), Color.FromArgb(255, 122, 194, 34), Color.FromArgb(255, 18, 134, 52), 90f))
                    g.FillRectangle(brGrn, 44, 68, 142, 42);
                using (var brBlu = new LinearGradientBrush(new RectangleF(48, 108, 134, 48), Color.FromArgb(255, 14, 118, 188), Color.FromArgb(255, 10, 52, 132), 90f))
                    g.FillRectangle(brBlu, 44, 112, 142, 46);
                g.ResetClip();
            }
            using (var brBand = new SolidBrush(Color.FromArgb(248, 252, 253, 255)))
                g.FillRectangle(brBand, 18, 67, 194, 38);
            using (var fInd = new Font("Arial Black", 30f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brNavy = new SolidBrush(Color.FromArgb(255, 12, 54, 142)))
            using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("INDOSIAR", fInd, brNavy, new RectangleF(16, 66, 198, 40), sf);
            }
            using (var final = WithBroadcastShadow(fg, 8)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }

    // 2) AUTHENTIC beIN SPORTS BROADCAST WATERMARK
    //    Signature purple organic rounded-corner pill ("beIN") + clean floating pure-white "SPORTS" + crisp red live indicator
    public static void BuildBeinSports(string outPng) {
        using (var fg = new Bitmap(540, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);
            // Iconic beIN purple pill (top-left & bottom-right sharp-ish, top-right & bottom-left rounded like real beIN SPORTS!)
            RectangleF pill = new RectangleF(10, 20, 196, 88);
            using (var gpPill = RoundedRect(pill, 12, 34, 12, 34))
            using (var brPur = new LinearGradientBrush(pill, Color.FromArgb(255, 110, 46, 168), Color.FromArgb(255, 76, 30, 128), 115f)) {
                g.FillPath(brPur, gpPill);
                // Subtle glossy top highlight
                g.SetClip(gpPill);
                using (var brHi = new LinearGradientBrush(new RectangleF(10, 20, 196, 40), Color.FromArgb(55, 255, 255, 255), Color.FromArgb(0, 255, 255, 255), 90f))
                    g.FillRectangle(brHi, 10, 20, 196, 40);
                g.ResetClip();
            }

            // "be" (smooth modern geometric lowercase) + "IN" (bold upright uppercase) inside purple pill
            using (var fBe = new Font("Segoe UI", 60f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var fIn = new Font("Bahnschrift", 64f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("be", fBe, brW, 33f, 61f, sf);
                g.DrawString("IN", fIn, brW, 102f, 65f, sf);
            }

            // Floating crisp white "SPORTS" (real beIN SPORTS HD has clean floating SPORTS beside the purple badge!)
            using (var fSp = new Font("Bahnschrift", 54f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.FromArgb(252, 255, 255, 255)))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("SPORTS", fSp, brW, 222f, 65f, sf);
            }

            // Crisp small broadcast crimson "LIVE" pill right of SPORTS
            RectangleF rLive = new RectangleF(426, 43, 94, 42);
            using (var gpLive = RoundedRect(rLive, 8, 8, 8, 8))
            using (var brRed = new SolidBrush(Color.FromArgb(245, 228, 22, 42))) {
                g.FillPath(brRed, gpLive);
            }
            using (var fL = new Font("Bahnschrift", 28f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("LIVE", fL, brW, new RectangleF(rLive.X, rLive.Y + 2, rLive.Width, rLive.Height), sfC);
            }

            using (var final = WithBroadcastShadow(fg, 10)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }

    // 3) AUTHENTIC ESPN BROADCAST WATERMARK
    //    Unmistakable wide-italic ESPN logotype with horizontal razor slice across upper third + sleek crimson/white LIVE tag
    public static void BuildEspn(string outPng) {
        using (var fg = new Bitmap(520, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);

            // Render iconic wide-italic sliced ESPN wordmark in crimson red with crisp white outline glow or pure iconic red
            using (var espnBuf = new Bitmap(380, 110, PixelFormat.Format32bppArgb))
            using (var eg = HQ(espnBuf)) {
                eg.Clear(Color.Transparent);
                using (var gp = new GraphicsPath())
                using (var fam = new FontFamily("Arial Black"))
                using (var sf = new StringFormat(StringFormat.GenericTypographic)) {
                    float[] xs = new float[] { 0f, 52f, 104f, 158f };
                    string[] lets = new string[] { "E", "S", "P", "N" };
                    for (int k = 0; k < 4; k++)
                        gp.AddString(lets[k], fam, (int)FontStyle.Bold, 84f, new PointF(xs[k], 0f), sf);
                    // Signature wide horizontal stretch + athletic forward italic slant
                    using (var mat = new Matrix(1.42f, 0f, -0.34f, 0.96f, 0f, 0f)) gp.Transform(mat);
                    RectangleF b = gp.GetBounds();
                    using (var shift = new Matrix(1f, 0f, 0f, 1f, 16f - b.Left, (110f - b.Height) * 0.5f - b.Top)) gp.Transform(shift);
                    b = gp.GetBounds();

                    // Vivid authentic ESPN Red fill
                    using (var brEspn = new LinearGradientBrush(b, Color.FromArgb(255, 240, 26, 36), Color.FromArgb(255, 198, 14, 24), 90f))
                        eg.FillPath(brEspn, gp);

                    // Signature clean horizontal razor-cut slice across upper 32% of all 4 letters!
                    eg.CompositingMode = CompositingMode.SourceCopy;
                    using (var brClear = new SolidBrush(Color.Transparent))
                        eg.FillRectangle(brClear, 0f, b.Top + b.Height * 0.28f, 380f, b.Height * 0.145f);
                    eg.CompositingMode = CompositingMode.SourceOver;
                }
                g.DrawImage(espnBuf, 6, 9, 360, 106);
            }

            // Clean translucent vertical divider + bold white "LIVE" (matching real ESPN HD broadcast!)
            using (var pDiv = new Pen(Color.FromArgb(215, 255, 255, 255), 3.5f))
                g.DrawLine(pDiv, 378f, 30f, 378f, 94f);
            using (var fL = new Font("Bahnschrift", 40f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.FromArgb(250, 255, 255, 255)))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("LIVE", fL, brW, 396f, 65f, sf);
            }

            using (var final = WithBroadcastShadow(fg, 10)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }

    // 4) AUTHENTIC SKY SPORTS BROADCAST WATERMARK
    //    Signature glossy blue ("sky") + vibrant crimson ("sports") rounded dual-pill + clean white translucent LIVE tag
    public static void BuildSkySports(string outPng) {
        using (var fg = new Bitmap(580, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);

            // Outer rounded dual-pill shape (left sky blue, right sports red, crisp glass sheen)
            RectangleF fullPill = new RectangleF(10, 20, 444, 88);
            using (var gpAll = RoundedRect(fullPill, 18, 18, 18, 18)) {
                g.SetClip(gpAll);
                // Left Sky Blue gradient
                RectangleF rSky = new RectangleF(10, 20, 162, 88);
                using (var brBlu = new LinearGradientBrush(rSky, Color.FromArgb(250, 20, 96, 214), Color.FromArgb(250, 10, 44, 134), 90f))
                    g.FillRectangle(brBlu, rSky);
                // Right Sky Sports Crimson gradient
                RectangleF rSp = new RectangleF(172, 20, 282, 88);
                using (var brRed = new LinearGradientBrush(rSp, Color.FromArgb(250, 224, 24, 34), Color.FromArgb(250, 166, 12, 20), 90f))
                    g.FillRectangle(brRed, rSp);
                // Subtle glass highlight across upper half (signature Sky Sports broadcast gloss!)
                using (var brGloss = new LinearGradientBrush(new RectangleF(10, 20, 444, 42), Color.FromArgb(72, 255, 255, 255), Color.FromArgb(8, 255, 255, 255), 90f))
                    g.FillRectangle(brGloss, 10, 20, 444, 42);
                g.ResetClip();
                using (var pRim = new Pen(Color.FromArgb(95, 255, 255, 255), 2f))
                    g.DrawPath(pRim, gpAll);
            }

            // Sleek modern lowercase "sky" + "sports"
            using (var fSky = new Font("Segoe UI", 60f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var fSpo = new Font("Segoe UI Semibold", 56f, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("sky", fSky, brW, new RectangleF(10, 13, 162, 92), sfC);
                g.DrawString("sports", fSpo, brW, new RectangleF(172, 15, 282, 90), sfC);
            }

            // Compact white/glass "LIVE" pill right next to Sky Sports
            RectangleF rLive = new RectangleF(464, 28, 102, 72);
            using (var gpL = RoundedRect(rLive, 12, 12, 12, 12))
            using (var brL = new SolidBrush(Color.FromArgb(238, 248, 250, 252))) {
                g.FillPath(brL, gpL);
            }
            using (var fL = new Font("Bahnschrift", 34f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brDark = new SolidBrush(Color.FromArgb(255, 16, 28, 58)))
            using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("LIVE", fL, brDark, new RectangleF(rLive.X, rLive.Y + 2, rLive.Width, rLive.Height), sfC);
            }

            using (var final = WithBroadcastShadow(fg, 10)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }

    // 5) AUTHENTIC TNT SPORTS BROADCAST WATERMARK
    //    Modern UK TNT Sports magenta-violet geometric pill ("TNT") + crisp pure-white "SPORTS" + red broadcast dot LIVE
    public static void BuildTntSports(string outPng) {
        using (var fg = new Bitmap(560, 128, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);

            // Signature vibrant TNT Sports violet -> magenta gradient badge
            RectangleF rTnt = new RectangleF(10, 20, 170, 88);
            using (var gpT = RoundedRect(rTnt, 14, 14, 14, 14))
            using (var brMag = new LinearGradientBrush(rTnt, Color.FromArgb(255, 98, 26, 152), Color.FromArgb(255, 224, 24, 118), 25f)) {
                g.FillPath(brMag, gpT);
                using (var pRim = new Pen(Color.FromArgb(110, 255, 255, 255), 2f))
                    g.DrawPath(pRim, gpT);
            }
            // Bold geometric "TNT" inside badge with iconic sleek top crossbar
            using (var fTnt = new Font("Arial Black", 52f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("TNT", fTnt, brW, new RectangleF(rTnt.X, rTnt.Y + 2, rTnt.Width, rTnt.Height), sfC);
            }

            // Floating pure white bold "SPORTS" (real TNT Sports UK UCL broadcast look!)
            using (var fSp = new Font("Bahnschrift", 54f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("SPORTS", fSp, brW, 196f, 65f, sf);
            }

            // Sleek divider + red dot + LIVE
            using (var pDiv = new Pen(Color.FromArgb(180, 255, 255, 255), 3f))
                g.DrawLine(pDiv, 408f, 34f, 408f, 92f);
            using (var brDot = new SolidBrush(Color.FromArgb(255, 236, 28, 52)))
                g.FillEllipse(brDot, 424f, 54f, 18f, 18f);
            using (var fL = new Font("Bahnschrift", 34f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("LIVE", fL, brW, 452f, 65f, sf);
            }

            using (var final = WithBroadcastShadow(fg, 10)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }

    // 6) AUTHENTIC DAZN BROADCAST WATERMARK
    //    Iconic stark double-bordered square mark with stacked geometric "DA" / "ZN" + minimalist LIVE
    public static void BuildDazn(string outPng) {
        using (var fg = new Bitmap(300, 140, PixelFormat.Format32bppArgb))
        using (var g = HQ(fg)) {
            g.Clear(Color.Transparent);

            // Iconic DAZN square box (black interior + crisp bold white geometric frame + stacked DA / ZN)
            RectangleF sq = new RectangleF(12, 12, 116, 116);
            using (var brBlk = new SolidBrush(Color.FromArgb(245, 10, 12, 16))) g.FillRectangle(brBlk, sq);
            using (var pOuter = new Pen(Color.White, 7f)) g.DrawRectangle(pOuter, sq.X + 3.5f, sq.Y + 3.5f, sq.Width - 7f, sq.Height - 7f);

            using (var fD = new Font("Arial Black", 42f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString("DA", fD, brW, new RectangleF(sq.X, sq.Y + 13f, sq.Width, 48f), sfC);
                g.DrawString("ZN", fD, brW, new RectangleF(sq.X, sq.Y + 58f, sq.Width, 48f), sfC);
            }

            // Minimalist clean floating LIVE tag beside DAZN square
            using (var brDot = new SolidBrush(Color.FromArgb(255, 229, 25, 45)))
                g.FillEllipse(brDot, 148f, 61f, 16f, 16f);
            using (var fL = new Font("Bahnschrift", 38f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var brW = new SolidBrush(Color.White))
            using (var sf = new StringFormat(StringFormat.GenericTypographic) { LineAlignment = StringAlignment.Center }) {
                g.DrawString("LIVE", fL, brW, 174f, 70f, sf);
            }

            using (var final = WithBroadcastShadow(fg, 10)) {
                Directory.CreateDirectory(Path.GetDirectoryName(outPng));
                final.Save(outPng, ImageFormat.Png);
            }
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$outDir  = Join-Path $modRoot 'assets\tv_watermarks'
$slBin   = Join-Path $modRoot 'assets\presets\scoreboards\indonesia_super_league\licence\game2dPes.bin'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

[FcTvWatermarkBuilder]::BuildIndosiar((Join-Path $outDir 'indosiar.png'), $slBin)
[FcTvWatermarkBuilder]::BuildBeinSports((Join-Path $outDir 'bein.png'))
[FcTvWatermarkBuilder]::BuildEspn((Join-Path $outDir 'espn.png'))
[FcTvWatermarkBuilder]::BuildSkySports((Join-Path $outDir 'skysports.png'))
[FcTvWatermarkBuilder]::BuildTntSports((Join-Path $outDir 'tntsports.png'))
[FcTvWatermarkBuilder]::BuildDazn((Join-Path $outDir 'dazn.png'))

Write-Host "Generated 6 authentic Broadcast TV Watermark PNGs -> $outDir" -ForegroundColor Green
