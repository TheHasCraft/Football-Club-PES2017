<#
  PES 2017 - PS5 DualSense Monochrome Button & Controller Builder (Football Club Edition)
  Replaces ALL Xbox One controller prompts & diagrams across PES 2017 with crisp PS5 DualSense Monochrome icons:
    1. workspace\staging\common\menu\font\ext_fnt.bin (WFNT, 90 RGBA glyphs):
         - Face buttons B/A/Y/X -> PS5 Monochrome Circle / Cross / Triangle / Square
         - Shoulders & Triggers RB/RT/LB/LT (+ tab header blue LB/RB/LT/RT) -> R1/R2/L1/L2
         - Menu/View -> PS5 OPTIONS / CREATE pills
         - RS/LS (+ directional arrows) -> R3/L3 (+ R/L directional)
         - Xbox round D-Pad -> Split PlayStation directional D-Pad
         - Cleans remaining Konami Blue utility icons in ext_fnt.bin -> Football Club Silver / Volt Green
    2. assets\ps5_sideSelectWin.png      (354x252 -> common\menu\general\sideSelectWin.bin)
    3. assets\ps5_sideMatchMembers.png   (354x252 -> common\menu\mode\sideMatchMembers.bin)
    4. assets\ps5_keyConfig.png          (1710x492 -> common\menu\mode\keyConfig.bin)
    5. assets\ps5_game2dReplayPs3.png    (128x64 -> common\menu\general\game2dReplayPs3.bin)

  Usage:
    powershell -ExecutionPolicy Bypass -File .\pipeline\build_ps5_buttons.ps1 [-PreviewDir <path>]
#>
param(
    [string]$PreviewDir = ''
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'Ps5DualSenseBuilder').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Collections.Generic;

public static class Ps5DualSenseBuilder {
    static uint ReadU32LE(byte[] b, int o) { return (uint)(b[o] | (b[o+1] << 8) | (b[o+2] << 16) | (b[o+3] << 24)); }
    static uint ReadU32BE(byte[] b, int o) { return ((uint)b[o] << 24) | ((uint)b[o+1] << 16) | ((uint)b[o+2] << 8) | b[o+3]; }
    static ushort ReadU16BE(byte[] b, int o) { return (ushort)((b[o] << 8) | b[o+1]); }
    static void WriteU32LE(byte[] b, int o, uint v) { b[o]=(byte)v; b[o+1]=(byte)(v>>8); b[o+2]=(byte)(v>>16); b[o+3]=(byte)(v>>24); }
    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static byte[] ZlibInflate(byte[] src, int offset) {
        using (var ms = new MemoryStream(src, offset + 2, src.Length - offset - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var outMs = new MemoryStream()) { ds.CopyTo(outMs); return outMs.ToArray(); }
    }

    static byte[] ZlibDeflate(byte[] raw) {
        using (var outMs = new MemoryStream()) {
            outMs.WriteByte(0x78); outMs.WriteByte(0xDA);
            using (var ds = new DeflateStream(outMs, CompressionLevel.Optimal, true)) { ds.Write(raw, 0, raw.Length); }
            uint a = 1, b = 0;
            for (int i = 0; i < raw.Length; i++) { a = (a + raw[i]) % 65521u; b = (b + a) % 65521u; }
            uint adler = (b << 16) | a;
            outMs.WriteByte((byte)((adler >> 24) & 0xFF)); outMs.WriteByte((byte)((adler >> 16) & 0xFF));
            outMs.WriteByte((byte)((adler >> 8) & 0xFF));  outMs.WriteByte((byte)(adler & 0xFF));
            return outMs.ToArray();
        }
    }

    static byte[] DecompressLzss0(byte[] src, int srcOff, int srcLen, int expectedSize) {
        byte[] output = new byte[expectedSize];
        byte[] ring = new byte[4096];
        int r = 0xFEE, ip = srcOff, ipEnd = srcOff + srcLen, op = 0, flags = 0, bits = 0;
        while (op < expectedSize && ip < ipEnd) {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0) { byte b = src[ip++]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            else {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++], b2 = src[ip++];
                int pos = b1 | ((b2 & 0xF0) << 4), len = (b2 & 0x0F) + 3;
                for (int k = 0; k < len && op < expectedSize; k++) { byte b = ring[(pos + k) & 0xFFF]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            }
            flags >>= 1; bits--;
        }
        if (op != expectedSize) throw new Exception("LZSS0 decode mismatch");
        return output;
    }

    static Bitmap DecodeArgbBin(string binPath) {
        byte[] packed = File.ReadAllBytes(binPath);
        byte[] raw = ZlibInflate(packed, 16);
        int txpOff = -1;
        for (int i = 0; i < Math.Min(512, raw.Length - 4); i++) {
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txpOff = i; break; }
        }
        int dataOff = (int)ReadU32BE(raw, txpOff + 0x74);
        int uncomp = (int)ReadU32BE(raw, txpOff + dataOff);
        int comp = (int)ReadU32BE(raw, txpOff + dataOff + 4);
        byte[] txdt = DecompressLzss0(raw, txpOff + dataOff + 8, comp, uncomp);
        int W = ReadU16BE(txdt, 16), H = ReadU16BE(txdt, 18);
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        byte[] bgra = new byte[W * H * 4];
        int src = 64;
        for (int i = 0; i < bgra.Length; i += 4) {
            bgra[i + 3] = txdt[src]; bgra[i + 2] = txdt[src + 1]; bgra[i + 1] = txdt[src + 2]; bgra[i] = txdt[src + 3];
            src += 4;
        }
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }

    static GraphicsPath RoundedRect(float x, float y, float w, float h, float r) {
        GraphicsPath p = new GraphicsPath();
        float d = r * 2f;
        p.AddArc(x, y, d, d, 180, 90);
        p.AddArc(x + w - d, y, d, d, 270, 90);
        p.AddArc(x + w - d, y + h - d, d, d, 0, 90);
        p.AddArc(x, y + h - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    // ============ PART 1: RENDER PS5 MONOCHROME GLYPHS FOR ext_fnt.bin ============

    static Bitmap RenderFaceButton(string symbol) {
        const int W = 36, H = 36;
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            // Sleek PS5 DualSense Monochrome dark obsidian disc + crisp silver-white bevel ring
            using (LinearGradientBrush fill = new LinearGradientBrush(
                new Point(0, 2), new Point(0, 34),
                Color.FromArgb(255, 34, 40, 50), Color.FromArgb(255, 14, 17, 22))) {
                g.FillEllipse(fill, 3.5f, 3.5f, 29f, 29f);
            }
            using (Pen outer = new Pen(Color.FromArgb(255, 224, 232, 242), 2.0f)) {
                g.DrawEllipse(outer, 3.5f, 3.5f, 29f, 29f);
            }

            // Crisp pure white monochrome PlayStation symbol (thick clean geometry for 720p/1080p legibility!)
            using (Pen symPen = new Pen(Color.FromArgb(255, 248, 251, 255), 2.5f)) {
                symPen.LineJoin = LineJoin.Round;
                symPen.StartCap = LineCap.Round;
                symPen.EndCap = LineCap.Round;

                float cx = 18f, cy = 18f;
                if (symbol == "CIRCLE") {
                    g.DrawEllipse(symPen, cx - 7.0f, cy - 7.0f, 14.0f, 14.0f);
                } else if (symbol == "CROSS") {
                    float d = 6.2f;
                    g.DrawLine(symPen, cx - d, cy - d, cx + d, cy + d);
                    g.DrawLine(symPen, cx + d, cy - d, cx - d, cy + d);
                } else if (symbol == "TRIANGLE") {
                    PointF[] tri = new PointF[] {
                        new PointF(cx, cy - 7.2f),
                        new PointF(cx + 7.2f, cy + 5.6f),
                        new PointF(cx - 7.2f, cy + 5.6f)
                    };
                    g.DrawPolygon(symPen, tri);
                } else if (symbol == "SQUARE") {
                    g.DrawRectangle(symPen, cx - 6.0f, cy - 6.0f, 12.0f, 12.0f);
                }
            }
        }
        return bmp;
    }

    static Color ParseHex(string hex) {
        hex = (hex ?? "#16FF6E").Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(255, 22, 255, 110);
        return Color.FromArgb(255, Convert.ToInt32(hex.Substring(0,2),16), Convert.ToInt32(hex.Substring(2,2),16), Convert.ToInt32(hex.Substring(4,2),16));
    }

    static Bitmap RenderShoulderTrigger(string label, bool isTrigger, bool voltTabStyle, Color voltCol) {
        const int W = 48, H = 36;
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;

            float x = 3f, y = isTrigger ? 4.5f : 6.5f;
            float w = 42f, h = isTrigger ? 27f : 23f;
            float rad = isTrigger ? 9f : 7f;

            using (GraphicsPath pill = RoundedRect(x, y, w, h, rad)) {
                using (LinearGradientBrush fill = new LinearGradientBrush(
                    new PointF(0, y), new PointF(0, y + h),
                    voltTabStyle ? Color.FromArgb(255, 22, 30, 36) : Color.FromArgb(255, 34, 40, 50),
                    Color.FromArgb(255, 12, 16, 22))) {
                    g.FillPath(fill, pill);
                }
                Color strokeCol = voltTabStyle ? voltCol : Color.FromArgb(255, 226, 234, 244);
                using (Pen p = new Pen(strokeCol, 2.0f)) {
                    g.DrawPath(p, pill);
                }
                if (isTrigger) {
                    // Subtle top curved ridge distinguishing L2/R2 trigger from L1/R1 bumper
                    using (Pen ridge = new Pen(Color.FromArgb(90, 230, 240, 250), 1.2f)) {
                        g.DrawLine(ridge, x + 9f, y + 3.5f, x + w - 9f, y + 3.5f);
                    }
                }
            }
            using (Font f = new Font("Segoe UI", 16.0f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 248, 251, 255)))
            using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                g.DrawString(label, f, tb, new RectangleF(x, y + 0.5f, w, h), sf);
            }
        }
        return bmp;
    }

    static Bitmap RenderPs5PillButton(bool isOptions) {
        const int W = 36, H = 36;
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;

            // DualSense pill button (lower center) + iconic 3 lines above (parallel for OPTIONS, radiating for CREATE)
            using (Pen iconPen = new Pen(Color.FromArgb(255, 235, 242, 250), 1.8f)) {
                iconPen.StartCap = LineCap.Round; iconPen.EndCap = LineCap.Round;
                if (isOptions) {
                    g.DrawLine(iconPen, 12f, 5.5f, 24f, 5.5f);
                    g.DrawLine(iconPen, 12f, 9.5f, 24f, 9.5f);
                    g.DrawLine(iconPen, 12f, 13.5f, 24f, 13.5f);
                } else {
                    g.DrawLine(iconPen, 18f, 12f, 18f, 4.5f);
                    g.DrawLine(iconPen, 14f, 13f, 9.5f, 7.5f);
                    g.DrawLine(iconPen, 22f, 13f, 26.5f, 7.5f);
                }
            }
            using (GraphicsPath pill = RoundedRect(12.5f, 17.5f, 11f, 14.5f, 5.2f)) {
                using (LinearGradientBrush fill = new LinearGradientBrush(
                    new Point(12, 17), new Point(12, 32),
                    Color.FromArgb(255, 40, 48, 60), Color.FromArgb(255, 16, 20, 26))) {
                    g.FillPath(fill, pill);
                }
                using (Pen border = new Pen(Color.FromArgb(255, 232, 240, 248), 1.8f)) {
                    g.DrawPath(border, pill);
                }
            }
        }
        return bmp;
    }

    static Bitmap RenderStickButton(string label, bool withArrows) {
        const int W = 36, H = 36;
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;

            if (withArrows) {
                // Crisp 4-way white directional arrows around smaller central stick circle (L / R)
                using (SolidBrush ab = new SolidBrush(Color.FromArgb(255, 232, 240, 248))) {
                    g.FillPolygon(ab, new PointF[] { new PointF(18, 1.5f), new PointF(22.5f, 6.5f), new PointF(13.5f, 6.5f) });
                    g.FillPolygon(ab, new PointF[] { new PointF(18, 34.5f), new PointF(22.5f, 29.5f), new PointF(13.5f, 29.5f) });
                    g.FillPolygon(ab, new PointF[] { new PointF(1.5f, 18), new PointF(6.5f, 13.5f), new PointF(6.5f, 22.5f) });
                    g.FillPolygon(ab, new PointF[] { new PointF(34.5f, 18), new PointF(29.5f, 13.5f), new PointF(29.5f, 22.5f) });
                }
                using (SolidBrush fill = new SolidBrush(Color.FromArgb(255, 20, 24, 32)))
                using (Pen ring = new Pen(Color.FromArgb(255, 232, 240, 248), 1.8f)) {
                    g.FillEllipse(fill, 8f, 8f, 20f, 20f);
                    g.DrawEllipse(ring, 8f, 8f, 20f, 20f);
                }
                using (Font f = new Font("Segoe UI", 13.5f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 248, 251, 255)))
                using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString(label, f, tb, new RectangleF(7f, 8.5f, 22f, 20f), sf);
                }
            } else {
                // R3 / L3 pressable thumbstick badge
                using (LinearGradientBrush fill = new LinearGradientBrush(
                    new Point(0, 3), new Point(0, 33),
                    Color.FromArgb(255, 36, 42, 52), Color.FromArgb(255, 14, 18, 24))) {
                    g.FillEllipse(fill, 3.5f, 3.5f, 29f, 29f);
                }
                using (Pen ring = new Pen(Color.FromArgb(255, 226, 234, 244), 2.0f))
                using (Pen inner = new Pen(Color.FromArgb(80, 210, 222, 236), 1.0f)) {
                    g.DrawEllipse(ring, 3.5f, 3.5f, 29f, 29f);
                    g.DrawEllipse(inner, 6.5f, 6.5f, 23f, 23f);
                }
                using (Font f = new Font("Segoe UI", 13.5f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 248, 251, 255)))
                using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                    g.DrawString(label, f, tb, new RectangleF(3f, 4f, 30f, 29f), sf);
                }
            }
        }
        return bmp;
    }

    // PlayStation signature split directional D-Pad (dir: 0=Up, 1=Right, 2=Down, 3=Left, -1=Neutral)
    static Bitmap RenderPsDpad(int activeDir, int W, int H) {
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            float cx = W * 0.5f, cy = H * 0.5f;
            float sc = Math.Min(W, H) / 36.0f;

            // Draw 4 separate PlayStation pentagonal directional keys pointing toward center
            for (int d = 0; d < 4; d++) {
                GraphicsState st = g.Save();
                g.TranslateTransform(cx, cy);
                g.RotateTransform(d * 90f);
                PointF[] key = new PointF[] {
                    new PointF(-4.4f * sc, -14.5f * sc),
                    new PointF( 4.4f * sc, -14.5f * sc),
                    new PointF( 4.4f * sc, -7.2f * sc),
                    new PointF( 0.0f,      -2.8f * sc),
                    new PointF(-4.4f * sc, -7.2f * sc)
                };
                bool act = (d == activeDir);
                using (SolidBrush br = new SolidBrush(act ? Color.FromArgb(255, 248, 251, 255) : Color.FromArgb(245, 32, 38, 46)))
                using (Pen pen = new Pen(act ? Color.FromArgb(255, 255, 255, 255) : Color.FromArgb(235, 165, 178, 194), 1.4f * sc)) {
                    pen.LineJoin = LineJoin.Round;
                    g.FillPolygon(br, key);
                    g.DrawPolygon(pen, key);
                }
                g.Restore(st);
            }
        }
        return bmp;
    }

    static void WriteGlyphPixels(byte[] wfntRaw, int wfOff, int glyphIdx, Bitmap bmp) {
        int rec = wfOff + 32 + glyphIdx * 16;
        int w = wfntRaw[rec + 6], h = wfntRaw[rec + 7];
        int dataOff = (int)ReadU32LE(wfntRaw, rec + 12);
        if (bmp.Width != w || bmp.Height != h)
            throw new Exception("Glyph " + glyphIdx + " dims mismatch: bmp=" + bmp.Width + "x" + bmp.Height + " vs wfnt=" + w + "x" + h);

        BitmapData bd = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] bgra = new byte[w * h * 4];
        Marshal.Copy(bd.Scan0, bgra, 0, bgra.Length);
        bmp.UnlockBits(bd);

        int dst = wfOff + dataOff;
        for (int i = 0; i < bgra.Length; i += 4) {
            wfntRaw[dst]     = bgra[i + 2]; // R
            wfntRaw[dst + 1] = bgra[i + 1]; // G
            wfntRaw[dst + 2] = bgra[i];     // B
            wfntRaw[dst + 3] = bgra[i + 3]; // A
            dst += 4;
        }
    }

    static void RecolorKonamiBlueGlyph(byte[] wfntRaw, int wfOff, int glyphIdx, bool toVoltAccent, Color voltCol) {
        int rec = wfOff + 32 + glyphIdx * 16;
        int w = wfntRaw[rec + 6], h = wfntRaw[rec + 7];
        int dataOff = (int)ReadU32LE(wfntRaw, rec + 12);
        int pos = wfOff + dataOff;
        for (int p = 0; p < w * h; p++) {
            byte r = wfntRaw[pos], g = wfntRaw[pos + 1], b = wfntRaw[pos + 2], a = wfntRaw[pos + 3];
            if (a > 0 && b > r + 20 && b > g + 5) {
                float lum = (0.28f * r + 0.52f * g + 0.20f * b);
                if (toVoltAccent) {
                    float boost = Math.Min(1.0f, (b / 255f) * 1.1f);
                    wfntRaw[pos]     = Clamp(voltCol.R * boost);
                    wfntRaw[pos + 1] = Clamp(voltCol.G * boost);
                    wfntRaw[pos + 2] = Clamp(voltCol.B * boost);
                } else {
                    float s = Math.Min(240f, lum * 1.35f + 45f);
                    wfntRaw[pos]     = Clamp(s * 0.92f);
                    wfntRaw[pos + 1] = Clamp(s * 0.97f);
                    wfntRaw[pos + 2] = Clamp(s * 1.04f);
                }
            }
            pos += 4;
        }
    }

    public static void BuildExtFnt(string bkpBin, string outBin, string previewPng, Color voltCol) {
        byte[] packed = File.ReadAllBytes(bkpBin);
        byte[] raw = ZlibInflate(packed, 16);
        int wf = 32;
        if (raw[wf] != 'W' || raw[wf+1] != 'F' || raw[wf+2] != 'N' || raw[wf+3] != 'T')
            throw new Exception("Not WFNT in " + bkpBin);

        var replacements = new Dictionary<int, Bitmap> {
            { 0,  RenderFaceButton("CIRCLE") },
            { 1,  RenderFaceButton("CROSS") },
            { 2,  RenderFaceButton("TRIANGLE") },
            { 3,  RenderFaceButton("SQUARE") },
            { 4,  RenderShoulderTrigger("R1", false, false, voltCol) },
            { 5,  RenderShoulderTrigger("R2", true,  false, voltCol) },
            { 6,  RenderShoulderTrigger("L1", false, false, voltCol) },
            { 7,  RenderShoulderTrigger("L2", true,  false, voltCol) },
            { 8,  RenderPs5PillButton(true) },
            { 9,  RenderPs5PillButton(false) },
            { 10, RenderStickButton("R3", false) },
            { 11, RenderStickButton("L3", false) },
            { 12, RenderStickButton("R",  true) },
            { 13, RenderStickButton("L",  true) },
            { 31, RenderPsDpad(0, 36, 36) },  // Up
            { 32, RenderPsDpad(1, 36, 36) },  // Right
            { 33, RenderPsDpad(2, 36, 36) },  // Down
            { 34, RenderPsDpad(3, 36, 36) },  // Left
            { 39, RenderPsDpad(-1, 36, 36) }, // Neutral
            { 63, RenderShoulderTrigger("L1", false, true, voltCol) },
            { 64, RenderShoulderTrigger("R1", false, true, voltCol) },
            { 65, RenderShoulderTrigger("L2", true,  true, voltCol) },
            { 66, RenderShoulderTrigger("R2", true,  true, voltCol) },
        };

        try {
            foreach (var kv in replacements) {
                WriteGlyphPixels(raw, wf, kv.Key, kv.Value);
            }
        } finally {
            foreach (var kv in replacements) {
                if (kv.Value != null) kv.Value.Dispose();
            }
        }
        // Clean remaining Konami blue icons inside ext_fnt.bin (incl. idx 53 cyan GP badge & idx 75 blue scout binoculars)
        foreach (int idx in new int[] { 15, 53, 55, 75, 83, 84 }) RecolorKonamiBlueGlyph(raw, wf, idx, true, voltCol);
        foreach (int idx in new int[] { 18, 19, 20, 21, 81, 82, 89 }) RecolorKonamiBlueGlyph(raw, wf, idx, false, voltCol);

        // Pack into WESYS zlib + 100% round-trip verify
        byte[] zData = ZlibDeflate(raw);
        byte[] outPacked = new byte[16 + zData.Length];
        outPacked[0] = 0xFF; outPacked[1] = 0x10; outPacked[2] = 0x51;
        outPacked[3] = (byte)'W'; outPacked[4] = (byte)'E'; outPacked[5] = (byte)'S'; outPacked[6] = (byte)'Y'; outPacked[7] = (byte)'S';
        WriteU32LE(outPacked, 8, (uint)zData.Length);
        WriteU32LE(outPacked, 12, (uint)raw.Length);
        Buffer.BlockCopy(zData, 0, outPacked, 16, zData.Length);

        byte[] check = ZlibInflate(outPacked, 16);
        if (check.Length != raw.Length) throw new Exception("ext_fnt round-trip length mismatch");
        for (int i = 0; i < raw.Length; i++) if (check[i] != raw[i]) throw new Exception("ext_fnt round-trip byte mismatch @" + i);

        Directory.CreateDirectory(Path.GetDirectoryName(outBin));
        File.WriteAllBytes(outBin, outPacked);

        if (!string.IsNullOrEmpty(previewPng)) {
            int count = (int)ReadU32LE(raw, wf + 12);
            int cols = 10, rows = (count + cols - 1) / cols, cw = 54, ch = 64;
            using (Bitmap sheet = new Bitmap(cols * cw, rows * ch, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(sheet))
            using (Font f = new Font("Consolas", 8f))
            using (Brush tb = new SolidBrush(voltCol)) {
                g.Clear(Color.FromArgb(255, 22, 26, 33));
                for (int i = 0; i < count; i++) {
                    int rec = wf + 32 + i * 16;
                    int w = raw[rec + 6], h = raw[rec + 7], off = (int)ReadU32LE(raw, rec + 12);
                    int cx = (i % cols) * cw + 3, cy = (i / cols) * ch + 14;
                    g.DrawString(string.Format("{0:D2}", i), f, tb, cx, cy - 13);
                    using (Bitmap gl = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
                        var bd = gl.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                        byte[] bg = new byte[w * h * 4];
                        int s = wf + off;
                        for (int p = 0; p < bg.Length && s + 3 < raw.Length; p += 4) {
                            bg[p] = raw[s+2]; bg[p+1] = raw[s+1]; bg[p+2] = raw[s]; bg[p+3] = raw[s+3]; s += 4;
                        }
                        Marshal.Copy(bg, 0, bd.Scan0, bg.Length);
                        gl.UnlockBits(bd);
                        g.DrawImage(gl, cx, cy, w, h);
                    }
                }
                Directory.CreateDirectory(Path.GetDirectoryName(previewPng));
                sheet.Save(previewPng, ImageFormat.Png);
            }
        }
    }

    // ============ PART 2: EXTRACT CLEAN TRANSPARENT PS5 DUALSENSE CUTOUT ============

    static Bitmap CutoutWhiteBgAndTrim(string rawPng) {
        using (Bitmap src = new Bitmap(rawPng)) {
            int W = src.Width, H = src.Height;
            BitmapData bd = src.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            src.UnlockBits(bd);

            // BFS flood-fill exterior white background from image borders (preserves internal white PS5 symbols 100%!)
            bool[] isBg = new bool[W * H];
            Queue<int> q = new Queue<int>(W * 4);
            Func<int, bool> isWhiteish = (idx) => {
                int o = idx * 4;
                return px[o] >= 225 && px[o+1] >= 225 && px[o+2] >= 225;
            };
            for (int x = 0; x < W; x++) {
                if (isWhiteish(x)) { isBg[x] = true; q.Enqueue(x); }
                int bIdx = (H - 1) * W + x;
                if (isWhiteish(bIdx)) { isBg[bIdx] = true; q.Enqueue(bIdx); }
            }
            for (int y = 0; y < H; y++) {
                int lIdx = y * W;
                if (!isBg[lIdx] && isWhiteish(lIdx)) { isBg[lIdx] = true; q.Enqueue(lIdx); }
                int rIdx = y * W + (W - 1);
                if (!isBg[rIdx] && isWhiteish(rIdx)) { isBg[rIdx] = true; q.Enqueue(rIdx); }
            }
            while (q.Count > 0) {
                int cur = q.Dequeue();
                int cx = cur % W, cy = cur / W;
                if (cx > 0     && !isBg[cur - 1] && isWhiteish(cur - 1)) { isBg[cur - 1] = true; q.Enqueue(cur - 1); }
                if (cx < W - 1 && !isBg[cur + 1] && isWhiteish(cur + 1)) { isBg[cur + 1] = true; q.Enqueue(cur + 1); }
                if (cy > 0     && !isBg[cur - W] && isWhiteish(cur - W)) { isBg[cur - W] = true; q.Enqueue(cur - W); }
                if (cy < H - 1 && !isBg[cur + W] && isWhiteish(cur + W)) { isBg[cur + W] = true; q.Enqueue(cur + W); }
            }

            // Clean anti-aliased alpha ramp on border pixels touching isBg (eliminates white fringe completely!)
            int minX = W, minY = H, maxX = -1, maxY = -1;
            for (int y = 0; y < H; y++) {
                int row = y * W;
                for (int x = 0; x < W; x++) {
                    int idx = row + x;
                    int o = idx * 4;
                    if (isBg[idx]) {
                        px[o] = 0; px[o+1] = 0; px[o+2] = 0; px[o+3] = 0;
                    } else {
                        bool touchesBg = (x > 0 && isBg[idx-1]) || (x < W-1 && isBg[idx+1]) || (y > 0 && isBg[idx-W]) || (y < H-1 && isBg[idx+W]);
                        if (touchesBg) {
                            float lum = (px[o] + px[o+1] + px[o+2]) / 3f;
                            if (lum > 150f) {
                                float a = Math.Max(0f, Math.Min(1f, (230f - lum) / 90f));
                                px[o+3] = Clamp(a * 255f);
                                // De-fringe dark body color
                                px[o] = Clamp(px[o] * 0.45f); px[o+1] = Clamp(px[o+1] * 0.45f); px[o+2] = Clamp(px[o+2] * 0.45f);
                            }
                        }
                        if (px[o+3] > 20) {
                            if (x < minX) minX = x; if (x > maxX) maxX = x;
                            if (y < minY) minY = y; if (y > maxY) maxY = y;
                        }
                    }
                }
            }

            int cw = maxX - minX + 1, ch = maxY - minY + 1;
            Bitmap trimmed = new Bitmap(cw, ch, PixelFormat.Format32bppArgb);
            BitmapData tbd = trimmed.LockBits(new Rectangle(0, 0, cw, ch), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] tpx = new byte[cw * ch * 4];
            for (int y = 0; y < ch; y++) {
                Buffer.BlockCopy(px, ((minY + y) * W + minX) * 4, tpx, y * cw * 4, cw * 4);
            }
            Marshal.Copy(tpx, 0, tbd.Scan0, tpx.Length);
            trimmed.UnlockBits(tbd);
            return trimmed;
        }
    }

    // Build sideSelectWin.png / sideMatchMembers.png (354x252) with silhouette, full DualSense, and white outline
    static void BuildSideSelectAtlas(Bitmap padCutout, string outPng, int padW, int padH, int tlX, int tlY, int trX, int trY, int blX, int blY, int outW, int outH) {
        const int W = 354, H = 252;
        // Scale cutout cleanly to fit (padW x padH)
        float sc = Math.Min((float)padW / padCutout.Width, (float)padH / padCutout.Height);
        int dw = (int)Math.Round(padCutout.Width * sc);
        int dh = (int)Math.Round(padCutout.Height * sc);
        int ox = (padW - dw) / 2, oy = (padH - dh) / 2;

        using (Bitmap scaledPad = new Bitmap(padW, padH, PixelFormat.Format32bppArgb))
        using (Bitmap atlas = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
            using (Graphics sg = Graphics.FromImage(scaledPad)) {
                sg.Clear(Color.Transparent);
                sg.InterpolationMode = InterpolationMode.HighQualityBicubic;
                sg.PixelOffsetMode = PixelOffsetMode.HighQuality;
                sg.DrawImage(padCutout, ox, oy, dw, dh);
            }

            // Build silhouette (Obsidian-Slate #3B495C @ alpha ~195, matching Konami silhouette)
            using (Bitmap silh = new Bitmap(padW, padH, PixelFormat.Format32bppArgb)) {
                BitmapData sbd = scaledPad.LockBits(new Rectangle(0, 0, padW, padH), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                byte[] spx = new byte[padW * padH * 4];
                Marshal.Copy(sbd.Scan0, spx, 0, spx.Length);
                scaledPad.UnlockBits(sbd);

                byte[] silPx = new byte[padW * padH * 4];
                for (int i = 0; i < spx.Length; i += 4) {
                    byte a = spx[i + 3];
                    silPx[i]     = 92; // B
                    silPx[i + 1] = 74; // G
                    silPx[i + 2] = 59; // R
                    silPx[i + 3] = Clamp(a * 0.78f);
                }
                BitmapData obd = silh.LockBits(new Rectangle(0, 0, padW, padH), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(silPx, 0, obd.Scan0, silPx.Length);
                silh.UnlockBits(obd);

                // Build crisp smooth white outer stroke (outline sprite bottom-left)
                using (Bitmap outline = new Bitmap(outW, outH, PixelFormat.Format32bppArgb)) {
                    int padOffX = (outW - padW) / 2, padOffY = (outH - padH) / 2;
                    float[] mask = new float[outW * outH];
                    for (int y = 0; y < padH; y++)
                        for (int x = 0; x < padW; x++)
                            mask[(y + padOffY) * outW + (x + padOffX)] = spx[(y * padW + x) * 4 + 3] / 255f;

                    // Distance-based smooth ring (thickness ~5px)
                    float strokeR = (outW > 110) ? 5.2f : 4.2f;
                    int ir = (int)Math.Ceiling(strokeR);
                    byte[] opx = new byte[outW * outH * 4];
                    for (int y = 0; y < outH; y++) {
                        for (int x = 0; x < outW; x++) {
                            float inside = mask[y * outW + x];
                            float minDist = 99f;
                            if (inside < 0.99f) {
                                for (int dy = -ir; dy <= ir; dy++) {
                                    int ny = y + dy; if (ny < 0 || ny >= outH) continue;
                                    for (int dx = -ir; dx <= ir; dx++) {
                                        int nx = x + dx; if (nx < 0 || nx >= outW) continue;
                                        if (mask[ny * outW + nx] > 0.5f) {
                                            float d = (float)Math.Sqrt(dx * dx + dy * dy);
                                            if (d < minDist) minDist = d;
                                        }
                                    }
                                }
                            }
                            float ringA = 0f;
                            if (minDist <= strokeR) {
                                ringA = Math.Min(1f, Math.Max(0f, strokeR + 0.6f - minDist)) * (1f - inside);
                            }
                            int o = (y * outW + x) * 4;
                            opx[o] = 255; opx[o+1] = 255; opx[o+2] = 255; opx[o+3] = Clamp(ringA * 255f);
                        }
                    }
                    BitmapData ubd = outline.LockBits(new Rectangle(0, 0, outW, outH), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(opx, 0, ubd.Scan0, opx.Length);
                    outline.UnlockBits(ubd);

                    using (Graphics g = Graphics.FromImage(atlas)) {
                        g.Clear(Color.Transparent);
                        g.DrawImage(silh, tlX, tlY);
                        g.DrawImage(scaledPad, trX, trY);
                        g.DrawImage(outline, blX, blY);
                    }
                    atlas.Save(outPng, ImageFormat.Png);
                }
            }
        }
    }

    // Build keyConfig.png (1710x492) keeping exact PES 2017 white label boxes + PS5 DualSense + precision callout lines
    static void BuildKeyConfigPng(string bkpKeyConfigBin, Bitmap padCutout, string outPng) {
        using (Bitmap orig = DecodeArgbBin(bkpKeyConfigBin)) {
            int W = orig.Width, H = orig.Height; // 1710 x 492
            // Preserve exact left label boxes (x=0..457) and right label boxes (x=1253..1709), clear center & old Xbox lines
            using (Graphics g = Graphics.FromImage(orig)) {
                g.CompositingMode = CompositingMode.SourceCopy;
                using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
                    g.FillRectangle(clear, 458, 0, 1252 - 458, H);
                }
                g.CompositingMode = CompositingMode.SourceOver;
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;

                // Draw crisp Midnight Black PS5 DualSense centered cleanly
                int padW = 590, padH = (int)Math.Round(590.0 * padCutout.Height / padCutout.Width); // ~590 x 382
                int padX = (W - padW) / 2;   // 560
                int padY = 82;               // 82..464
                g.DrawImage(padCutout, padX, padY, padW, padH);

                // Precision white callout leader lines (matching original PES 2017 Button Config mapping!):
                // Left Box 1 (y=88)  -> R2 (right trigger outer top)
                // Left Box 2 (y=193) -> R1 (right shoulder inner top)
                // Left Box 3 (y=298) -> L2 (left trigger outer top)
                // Left Box 4 (y=403) -> L1 (left shoulder inner top)
                // Right Box 1 (y=88) -> Square (left face button)
                // Right Box 2 (y=193)-> Triangle (top face button)
                // Right Box 3 (y=298)-> Circle (right face button)
                // Right Box 4 (y=403)-> Cross (bottom face button)
                float lEdge = 457f, rEdge = 1253f;
                // Measured exact DualSense button centers in padRect (560, 82, 590, 382):
                float r2X = padX + padW * 0.862f, r2Y = padY + padH * 0.030f;
                float r1X = padX + padW * 0.798f, r1Y = padY + padH * 0.030f;
                float l2X = padX + padW * 0.138f, l2Y = padY + padH * 0.030f;
                float l1X = padX + padW * 0.202f, l1Y = padY + padH * 0.030f;

                float sqX = padX + padW * 0.742f, sqY = padY + padH * 0.305f;
                float trX = padX + padW * 0.818f, trY = padY + padH * 0.195f;
                float ciX = padX + padW * 0.892f, ciY = padY + padH * 0.305f;
                float crX = padX + padW * 0.818f, crY = padY + padH * 0.415f;

                using (Pen shadowPen = new Pen(Color.FromArgb(145, 0, 0, 0), 4.2f))
                using (Pen linePen   = new Pen(Color.FromArgb(255, 244, 248, 255), 2.4f)) {
                    shadowPen.LineJoin = LineJoin.Miter;
                    linePen.LineJoin   = LineJoin.Miter;

                    PointF[][] lines = new PointF[][] {
                        // Left 1 -> R2 (outer right shoulder trigger)
                        new PointF[] { new PointF(lEdge, 88), new PointF(476, 88), new PointF(476, 48), new PointF(r2X, 48), new PointF(r2X, r2Y) },
                        // Left 2 -> R1 (inner right shoulder bumper)
                        new PointF[] { new PointF(lEdge, 193), new PointF(494, 193), new PointF(494, 62), new PointF(r1X, 62), new PointF(r1X, r1Y) },
                        // Left 3 -> L2 (outer left shoulder trigger)
                        new PointF[] { new PointF(lEdge, 298), new PointF(512, 298), new PointF(512, 76), new PointF(l2X, 76), new PointF(l2X, l2Y) },
                        // Left 4 -> L1 (inner left shoulder bumper)
                        new PointF[] { new PointF(lEdge, 403), new PointF(530, 403), new PointF(530, 90), new PointF(l1X, 90), new PointF(l1X, l1Y) },
                        // Right 1 -> Square (left face button)
                        new PointF[] { new PointF(rEdge, 88), new PointF(1178, 88), new PointF(1178, 126), new PointF(sqX, 126), new PointF(sqX, sqY - 22f) },
                        // Right 2 -> Triangle (top face button)
                        new PointF[] { new PointF(rEdge, 193), new PointF(1196, 193), new PointF(1196, trY), new PointF(trX + 20f, trY) },
                        // Right 3 -> Circle (right face button)
                        new PointF[] { new PointF(rEdge, 298), new PointF(1196, 298), new PointF(1196, ciY), new PointF(ciX + 20f, ciY) },
                        // Right 4 -> Cross (bottom face button)
                        new PointF[] { new PointF(rEdge, 403), new PointF(1178, 403), new PointF(1178, crY + 42f), new PointF(crX, crY + 42f), new PointF(crX, crY + 20f) }
                    };

                    foreach (var pts in lines) {
                        g.DrawLines(shadowPen, pts);
                        g.DrawLines(linePen, pts);
                    }
                }
            }
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // Build game2dReplayPs3.png (128x64): keep Play/FF/Pause, swap Xbox D-Pad & RS -> Split PS D-Pad & PS5 R3
    static void BuildReplayHudPng(string bkpReplayBin, string outPng) {
        using (Bitmap orig = DecodeArgbBin(bkpReplayBin))
        using (Bitmap dpad = RenderPsDpad(-1, 30, 30))
        using (Bitmap r3   = RenderStickButton("R3", false)) {
            using (Graphics g = Graphics.FromImage(orig)) {
                g.CompositingMode = CompositingMode.SourceCopy;
                using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
                    g.FillRectangle(clear, 0, 0, 70, 33);
                }
                g.CompositingMode = CompositingMode.SourceOver;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(dpad, 3, 1, 29, 29);
                g.DrawImage(r3,   36, 0, 31, 31);
            }
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    public static void BuildAll(string bkpDir, string desDir, string liveDir, string previewDir, string accentVoltHex) {
        bool makePrev = !string.IsNullOrWhiteSpace(previewDir);
        string extPrev = makePrev ? Path.Combine(previewDir, "ps5_ext_fnt_preview.png") : null;
        Color voltCol = ParseHex(accentVoltHex);

        // 1. Build ext_fnt.bin directly into workspace\staging
        BuildExtFnt(
            Path.Combine(bkpDir,  @"common\menu\font\ext_fnt.bin"),
            Path.Combine(liveDir, @"common\menu\font\ext_fnt.bin"),
            extPrev,
            voltCol
        );

        // 2. Cutout PS5 DualSense master & build 4 controller PNGs in assets (compiled by build_mod_bins.ps1!)
        string rawPad = Path.Combine(desDir, "ps5_dualsense_raw.png");
        if (!File.Exists(rawPad)) throw new FileNotFoundException("PS5 DualSense raw render not found", rawPad);

        using (Bitmap cutout = CutoutWhiteBgAndTrim(rawPad)) {
            cutout.Save(Path.Combine(desDir, "ps5_dualsense_cutout.png"), ImageFormat.Png);
            BuildSideSelectAtlas(cutout, Path.Combine(desDir, "ps5_sideSelectWin.png"),    139, 93, 19, 17, 196, 17, 13, 137, 151, 105);
            BuildSideSelectAtlas(cutout, Path.Combine(desDir, "ps5_sideMatchMembers.png"),  82, 54, 47, 36, 224, 36, 41, 156,  94,  66);
            BuildKeyConfigPng(Path.Combine(bkpDir, @"common\menu\mode\keyConfig.bin"), cutout, Path.Combine(desDir, "ps5_keyConfig.png"));
        }
        BuildReplayHudPng(Path.Combine(bkpDir, @"common\menu\general\game2dReplayPs3.bin"), Path.Combine(desDir, "ps5_game2dReplayPs3.png"));
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme   = Get-ModThemeConfig -ModRoot $modRoot
$bkpDir  = Join-Path $modRoot 'workspace\vanilla_backup'
$desDir  = Join-Path $modRoot 'assets'
$liveDir = Join-Path $modRoot 'workspace\staging'

[Ps5DualSenseBuilder]::BuildAll($bkpDir, $desDir, $liveDir, $PreviewDir, $theme.colors.accentVolt)
Write-Output "Built PS5 DualSense Monochrome ext_fnt.bin + 4 controller PNGs (theme=$($theme.preset))!"
