<#
  PES 2017 - Football Club Global UI Chrome Composer (PS5 DualSense Edition)
  Reads original cmnTexturePes.bin, cmnTexture.bin, and cmnPlate.bin from workspace\vanilla_backup
  and generates Football Club PNG atlases (Obsidian + Brushed Silver + Volt Green #16FF6E):
    - assets\cmnTexturePes_fc.png (255x105)
    - assets\cmnTexture_fc.png    (510x288) — includes PS5 Monochrome R3 icon replacing Xbox RS!
    - assets\cmnPlate_fc.png      (126x81)

  Usage:
    powershell -ExecutionPolicy Bypass -File .\pipeline\compose_fc_chrome.ps1 [-PreviewDir <path>]
#>
param(
    [string]$PreviewDir = ''
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcChromeComposer').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcChromeComposer {
    static uint ReadU32BE(byte[] b, int o) { return ((uint)b[o] << 24) | ((uint)b[o+1] << 16) | ((uint)b[o+2] << 8) | b[o+3]; }
    static ushort ReadU16BE(byte[] b, int o) { return (ushort)((b[o] << 8) | b[o+1]); }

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
        if (!File.Exists(binPath)) throw new FileNotFoundException("Backup bin not found", binPath);
        byte[] packed = File.ReadAllBytes(binPath);
        if (packed.Length < 20 || packed[3] != 'W' || packed[4] != 'E' || packed[5] != 'S' || packed[6] != 'Y' || packed[7] != 'S')
            throw new Exception("Invalid WESYS header in " + binPath);
        if (packed[16] != 0x78)
            throw new Exception("Unexpected zlib stream header in " + binPath);

        byte[] raw;
        using (var ms = new MemoryStream(packed, 18, packed.Length - 18))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var outMs = new MemoryStream()) { ds.CopyTo(outMs); raw = outMs.ToArray(); }

        int txpOff = -1;
        for (int i = 0; i < Math.Min(256, raw.Length - 4); i++) {
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txpOff = i; break; }
        }
        if (txpOff < 0) throw new Exception("TXP2 header not found in " + binPath);

        int dataOff = (int)ReadU32BE(raw, txpOff + 0x74);
        int uncomp = (int)ReadU32BE(raw, txpOff + dataOff);
        int comp = (int)ReadU32BE(raw, txpOff + dataOff + 4);
        byte[] txdt = DecompressLzss0(raw, txpOff + dataOff + 8, comp, uncomp);
        if (txdt.Length < 64 || txdt[0] != 'T' || txdt[1] != 'X' || txdt[2] != 'D' || txdt[3] != 'T')
            throw new Exception("Invalid TXDT payload in " + binPath);

        uint pixFmt = ReadU32BE(txdt, 20);
        if (pixFmt != 0x11221015u)
            throw new Exception("Expected ARGB8888 (0x11221015) in " + binPath + ", got 0x" + pixFmt.ToString("X8"));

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

    static void RgbToHsv(byte r, byte g, byte b, out float h, out float s, out float v) {
        float rf = r / 255f, gf = g / 255f, bf = b / 255f;
        float max = Math.Max(rf, Math.Max(gf, bf));
        float min = Math.Min(rf, Math.Min(gf, bf));
        float d = max - min;
        v = max;
        s = max > 0f ? d / max : 0f;
        if (d == 0f) { h = 0f; }
        else if (max == rf) { h = 60f * (((gf - bf) / d) % 6f); }
        else if (max == gf) { h = 60f * (((bf - rf) / d) + 2f); }
        else { h = 60f * (((rf - gf) / d) + 4f); }
        if (h < 0f) h += 360f;
    }

    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static Color ParseHex(string hex) {
        hex = (hex ?? "#16FF6E").Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(255, 22, 255, 110);
        return Color.FromArgb(255,
            Convert.ToInt32(hex.Substring(0, 2), 16),
            Convert.ToInt32(hex.Substring(2, 2), 16),
            Convert.ToInt32(hex.Substring(4, 2), 16));
    }

    static void TransformKonamiBluePixel(ref byte r, ref byte g, ref byte b, bool darkMutedToObsidian, Color voltCol) {
        float h, s, v;
        RgbToHsv(r, g, b, out h, out s, out v);
        if (h < 185f || h > 255f || s < 0.14f) return;

        float brightThreshold = darkMutedToObsidian ? 0.68f : 0.42f;
        if (s >= 0.58f && v >= brightThreshold) {
            float boost = Math.Min(1.0f, v * 1.15f);
            float satMix = Math.Min(1.0f, (s - 0.50f) / 0.35f);
            float vr = voltCol.R * boost, vg = voltCol.G * boost, vb = voltCol.B * boost;
            float grey = (0.25f * r + 0.55f * g + 0.20f * b) * 1.05f;
            r = Clamp(grey * (1f - satMix) + vr * satMix);
            g = Clamp(grey * (1f - satMix) + vg * satMix);
            b = Clamp(grey * (1f - satMix) + vb * satMix);
        } else if (v >= 0.65f && s < 0.58f) {
            float lum = (0.28f * r + 0.52f * g + 0.20f * b);
            r = Clamp(lum * 0.96f); g = Clamp(lum * 1.00f); b = Clamp(lum * 1.05f);
        } else if (darkMutedToObsidian) {
            float lum = (0.25f * r + 0.50f * g + 0.25f * b);
            float scale = 0.48f;
            r = Clamp(lum * scale * 0.85f); g = Clamp(lum * scale * 1.00f); b = Clamp(lum * scale * 1.16f);
        } else {
            float lum = (0.28f * r + 0.52f * g + 0.20f * b) * 1.08f;
            r = Clamp(lum * 0.92f); g = Clamp(lum * 0.99f); b = Clamp(lum * 1.06f);
        }
    }

    static void DrawFcBrandLogo(Graphics g, Bitmap logoBmp, int x, int y, int w, int h) {
        g.CompositingMode = CompositingMode.SourceCopy;
        using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
            g.FillRectangle(clear, x, y, w, h);
        }
        g.CompositingMode = CompositingMode.SourceOver;
        g.SmoothingMode = SmoothingMode.HighQuality;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;

        float scale = Math.Min((float)w / logoBmp.Width, (float)h / logoBmp.Height);
        int dw = (int)Math.Round(logoBmp.Width * scale);
        int dh = (int)Math.Round(logoBmp.Height * scale);
        int dy = y + (h - dh) / 2;
        g.DrawImage(logoBmp, new Rectangle(x, dy, dw, dh), 0, 0, logoBmp.Width, logoBmp.Height, GraphicsUnit.Pixel);
    }

    // Replace Xbox "RS" sprite (x=352..380, y=142..170) in cmnTexture.bin with PS5 DualSense Monochrome "R3" icon
    static void DrawPs5R3Icon(Graphics g, int x, int y, int w, int h) {
        g.CompositingMode = CompositingMode.SourceCopy;
        using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
            g.FillRectangle(clear, x, y, w, h);
        }
        g.CompositingMode = CompositingMode.SourceOver;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;

        float cx = x + w * 0.5f;
        float cy = y + h * 0.5f;
        // Subtle stem under stick cap + crisp dark carbon circle + bright silver-white PS5 ring
        using (SolidBrush stem = new SolidBrush(Color.FromArgb(240, 26, 30, 38))) {
            g.FillRectangle(stem, cx - 3.5f, cy + 7.5f, 7f, 6f);
        }
        using (SolidBrush fill = new SolidBrush(Color.FromArgb(250, 18, 22, 28)))
        using (Pen ring = new Pen(Color.FromArgb(255, 232, 238, 246), 1.8f)) {
            g.FillEllipse(fill, x + 3f, y + 3f, w - 6f, h - 7f);
            g.DrawEllipse(ring, x + 3f, y + 3f, w - 6f, h - 7f);
        }
        using (Font f = new Font("Segoe UI", 9.5f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 245, 248, 252)))
        using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
            g.DrawString("R3", f, tb, new RectangleF(x + 2f, y + 3.5f, w - 4f, h - 7f), sf);
        }
    }

    public static void BuildAllChrome(string bkpDir, string outDir, string previewDir, string accentVoltHex, string deepHex) {
        Directory.CreateDirectory(outDir);
        bool makePrev = !string.IsNullOrWhiteSpace(previewDir);
        if (makePrev) Directory.CreateDirectory(previewDir);
        Color voltCol = ParseHex(accentVoltHex);
        Color deepCol = ParseHex(deepHex);
        float dHiR = deepCol.R * 0.72f + 7f, dHiG = deepCol.G * 0.72f + 8f, dHiB = deepCol.B * 0.72f + 10f;
        float dLoR = deepCol.R * 0.40f + 5f, dLoG = deepCol.G * 0.40f + 6f, dLoB = deepCol.B * 0.40f + 8f;

        // 1. cmnTexturePes.bin (255x105)
        using (Bitmap bmp = DecodeArgbBin(Path.Combine(bkpDir, @"common\menu\system\cmnTexturePes.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, buf, 0, buf.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (buf[i + 3] == 0) continue;
                    if (x <= 126 && y <= 24) {
                        float t = y / 24.0f;
                        buf[i]     = Clamp(dHiB * (1f - t) + dLoB * t);
                        buf[i + 1] = Clamp(dHiG * (1f - t) + dLoG * t);
                        buf[i + 2] = Clamp(dHiR * (1f - t) + dLoR * t);
                        continue;
                    }
                    if (x >= 246 && y <= 14) {
                        float t = (y % 6) / 5.0f;
                        buf[i]     = Clamp((dHiB * 1.12f) * (1f - t) + (dLoB * 1.25f) * t);
                        buf[i + 1] = Clamp((dHiG * 1.12f) * (1f - t) + (dLoG * 1.25f) * t);
                        buf[i + 2] = Clamp((dHiR * 1.12f) * (1f - t) + (dLoR * 1.25f) * t);
                        continue;
                    }
                    byte b = buf[i], g = buf[i + 1], r = buf[i + 2];
                    TransformKonamiBluePixel(ref r, ref g, ref b, true, voltCol);
                    buf[i] = b; buf[i + 1] = g; buf[i + 2] = r;
                }
            }
            Marshal.Copy(buf, 0, bd.Scan0, buf.Length);
            bmp.UnlockBits(bd);
            SaveOutput(bmp, Path.Combine(outDir, "cmnTexturePes_fc.png"), makePrev ? Path.Combine(previewDir, "fc_prev_cmnTexturePes.png") : null);
        }

        // 2. cmnTexture.bin (510x288)
        using (Bitmap bmp = DecodeArgbBin(Path.Combine(bkpDir, @"common\menu\system\cmnTexture.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, buf, 0, buf.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    if (y <= 40 && x <= 425) continue;
                    if (y >= 44 && y <= 124 && x <= 245) continue;
                    int i = (y * W + x) * 4;
                    if (buf[i + 3] == 0) continue;
                    byte b = buf[i], g = buf[i + 1], r = buf[i + 2];
                    TransformKonamiBluePixel(ref r, ref g, ref b, false, voltCol);
                    buf[i] = b; buf[i + 1] = g; buf[i + 2] = r;
                }
            }
            Marshal.Copy(buf, 0, bd.Scan0, buf.Length);
            bmp.UnlockBits(bd);

            string logoPath = Path.Combine(outDir, @"brand_flat\lockup_green_white.png");
            if (!File.Exists(logoPath)) logoPath = Path.Combine(outDir, "logo_football_club_transparent.png");
            if (!File.Exists(logoPath)) throw new FileNotFoundException("Logo PNG tidak ditemukan", logoPath);
            using (Bitmap logoBmp = new Bitmap(logoPath))
            using (Graphics g = Graphics.FromImage(bmp)) {
                DrawFcBrandLogo(g, logoBmp, 3, 3, 419, 35);
                DrawFcBrandLogo(g, logoBmp, 3, 48, 237, 30);
                DrawFcBrandLogo(g, logoBmp, 3, 90, 237, 30);
                // Replace Xbox RS icon (x=352..380, y=142..170) with PS5 Monochrome R3!
                DrawPs5R3Icon(g, 351, 141, 31, 31);
            }
            SaveOutput(bmp, Path.Combine(outDir, "cmnTexture_fc.png"), makePrev ? Path.Combine(previewDir, "fc_prev_cmnTexture.png") : null);
        }

        // 3. cmnPlate.bin (126x81) — Clean Football Club Neutral Frosted Panels + Crisp Obsidian Dark Plates + Theme Focus Trim (0 blue tint!)
        using (Bitmap bmp = DecodeArgbBin(Path.Combine(bkpDir, @"common\menu\system\cmnPlate.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, buf, 0, buf.Length);
            for (int i = 0; i < buf.Length; i += 4) {
                if (buf[i + 3] == 0) continue;
                byte b = buf[i], g = buf[i + 1], r = buf[i + 2];
                TransformKonamiBluePixel(ref r, ref g, ref b, true, voltCol);
                // Strip any remaining subtle low-saturation blue cast on frosted gray/silver panels & dark borders -> pure neutral Football Club Platinum/Obsidian
                float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                if (h >= 175f && h <= 265f && s < 0.28f) {
                    float lum = 0.28f * r + 0.56f * g + 0.16f * b;
                    if (v < 0.35f) {
                        r = Clamp(lum * 0.80f); g = Clamp(lum * 0.84f); b = Clamp(lum * 0.88f);
                    } else {
                        r = Clamp(lum * 1.00f); g = Clamp(lum * 1.01f); b = Clamp(lum * 1.00f);
                    }
                }
                buf[i] = b; buf[i + 1] = g; buf[i + 2] = r;
            }
            Marshal.Copy(buf, 0, bd.Scan0, buf.Length);
            bmp.UnlockBits(bd);
            SaveOutput(bmp, Path.Combine(outDir, "cmnPlate_fc.png"), makePrev ? Path.Combine(previewDir, "fc_prev_cmnPlate.png") : null);
        }
    }

    static void SaveOutput(Bitmap bmp, string outPng, string prevPng) {
        bmp.Save(outPng, ImageFormat.Png);
        if (string.IsNullOrEmpty(prevPng)) return;
        using (Bitmap prev = new Bitmap(bmp.Width, bmp.Height, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(prev)) {
            for (int y = 0; y < bmp.Height; y += 8)
                for (int x = 0; x < bmp.Width; x += 8)
                    using (Brush br = new SolidBrush(((x/8 + y/8) % 2 == 0) ? Color.FromArgb(36, 40, 48) : Color.FromArgb(22, 25, 31)))
                        g.FillRectangle(br, x, y, 8, 8);
            g.DrawImage(bmp, 0, 0);
            prev.Save(prevPng, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme   = Get-ModThemeConfig -ModRoot $modRoot
$bkpDir  = Join-Path $modRoot 'workspace\vanilla_backup'
$outDir  = Join-Path $modRoot 'assets'

[FcChromeComposer]::BuildAllChrome($bkpDir, $outDir, $PreviewDir, $theme.colors.accentVolt, $theme.colors.accentEmeraldDeep)
Write-Output "Generated Football Club UI Chrome PNGs (cmnTexturePes_fc, cmnTexture_fc [PS5 R3], cmnPlate_fc; theme=$($theme.preset))!"
