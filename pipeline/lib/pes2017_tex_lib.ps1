<#
  PES 2017 - Shared C# Texture, Compression, Color & Theme Helper Library
  Dot-source this file from any composer script to get [Pes2017TexLib] and Get-ModThemeConfig
  with zero duplicate Add-Type errors and zero unintended script side-effects.
#>
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression

if (-not ([System.Management.Automation.PSTypeName]'Pes2017TexLib').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class Pes2017TexLib {
    public static uint U32LE(byte[] b, int o) { return (uint)b[o]|((uint)b[o+1]<<8)|((uint)b[o+2]<<16)|((uint)b[o+3]<<24); }
    public static uint U32BE(byte[] b, int o) { return ((uint)b[o]<<24)|((uint)b[o+1]<<16)|((uint)b[o+2]<<8)|b[o+3]; }
    public static ushort U16BE(byte[] b, int o) { return (ushort)((b[o]<<8)|b[o+1]); }
    public static void W32LE(byte[] b, int o, uint v) { b[o]=(byte)v; b[o+1]=(byte)(v>>8); b[o+2]=(byte)(v>>16); b[o+3]=(byte)(v>>24); }
    public static void W32BE(byte[] b, int o, uint v) { b[o]=(byte)(v>>24); b[o+1]=(byte)(v>>16); b[o+2]=(byte)(v>>8); b[o+3]=(byte)v; }
    public static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    public static Color HexColor(int alpha, string hex) {
        if (string.IsNullOrWhiteSpace(hex)) return Color.FromArgb(alpha, 17, 232, 106);
        hex = hex.Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(alpha, 17, 232, 106);
        int r, g, b;
        if (!int.TryParse(hex.Substring(0, 2), System.Globalization.NumberStyles.HexNumber, null, out r) ||
            !int.TryParse(hex.Substring(2, 2), System.Globalization.NumberStyles.HexNumber, null, out g) ||
            !int.TryParse(hex.Substring(4, 2), System.Globalization.NumberStyles.HexNumber, null, out b))
            return Color.FromArgb(alpha, 17, 232, 106);
        return Color.FromArgb(alpha, r, g, b);
    }

    public static Graphics HQ(Bitmap bmp) {
        Graphics g = Graphics.FromImage(bmp);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    public static byte[] ZlibInflate(byte[] src, int offset, int compLen) {
        using (var ms = new MemoryStream(src, offset + 2, compLen - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var o = new MemoryStream()) { ds.CopyTo(o); return o.ToArray(); }
    }

    public static byte[] ZlibDeflate(byte[] raw) {
        using (var outMs = new MemoryStream()) {
            outMs.WriteByte(0x78);
            outMs.WriteByte(0xDA);
            using (var ds = new DeflateStream(outMs, CompressionLevel.Optimal, true)) {
                ds.Write(raw, 0, raw.Length);
            }
            uint a = 1, b = 0;
            for (int i = 0; i < raw.Length; i++) {
                a = (a + raw[i]) % 65521u;
                b = (b + a) % 65521u;
            }
            uint adler = (b << 16) | a;
            outMs.WriteByte((byte)(adler >> 24));
            outMs.WriteByte((byte)(adler >> 16));
            outMs.WriteByte((byte)(adler >> 8));
            outMs.WriteByte((byte)(adler & 0xFF));
            return outMs.ToArray();
        }
    }

    public static byte[] PackWesys(byte[] raw, byte b0, byte b1, byte b2) {
        byte[] z = ZlibDeflate(raw);
        byte[] outBuf = new byte[16 + z.Length];
        outBuf[0] = b0; outBuf[1] = b1; outBuf[2] = b2;
        outBuf[3] = (byte)'W'; outBuf[4] = (byte)'E'; outBuf[5] = (byte)'S'; outBuf[6] = (byte)'Y'; outBuf[7] = (byte)'S';
        W32LE(outBuf, 8, (uint)z.Length);
        W32LE(outBuf, 12, (uint)raw.Length);
        Buffer.BlockCopy(z, 0, outBuf, 16, z.Length);
        return outBuf;
    }

    public static byte[] DecompressLzss0(byte[] src, int srcOff, int srcLen, int expectedSize) {
        byte[] output = new byte[expectedSize], ring = new byte[4096];
        int r = 0xFEE, ip = srcOff, ipEnd = srcOff + srcLen, op = 0, flags = 0, bits = 0;
        while (op < expectedSize && ip < ipEnd) {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0) { byte b = src[ip++]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            else {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++], b2 = src[ip++], pos = b1 | ((b2 & 0xF0) << 4), len = (b2 & 0x0F) + 3;
                for (int k = 0; k < len && op < expectedSize; k++) { byte b = ring[(pos + k) & 0xFFF]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            }
            flags >>= 1; bits--;
        }
        if (op != expectedSize) throw new Exception("LZSS0 decode mismatch: " + op + " != " + expectedSize);
        return output;
    }

    // Universal PES 2017 TXP2/TXDT texture decoder (ARGB8888 0x11221015, Konami DXT1 0x11221016, Konami DXT5 0x1122101A)
    public static Bitmap DecodeBinTex(string binPath, int texIdx) {
        byte[] pk = File.ReadAllBytes(binPath);
        int csz = (int)U32LE(pk, 8);
        byte[] raw = ZlibInflate(pk, 16, csz);
        int txp = -1;
        for (int i = 0; i < Math.Min(512, raw.Length - 4); i++)
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
        if (txp < 0) throw new Exception("TXP2 header not found in " + binPath);
        int dOff = (int)U32BE(raw, txp + 0x74 + texIdx * 12);
        int un = (int)U32BE(raw, txp + dOff), cp = (int)U32BE(raw, txp + dOff + 4);
        byte[] tx = DecompressLzss0(raw, txp + dOff + 8, cp, un);
        int W = U16BE(tx, 16), H = U16BE(tx, 18);
        uint fmt = U32BE(tx, 20);
        byte[] bgra = new byte[W * H * 4];
        if (fmt == 0x11221015u) {
            int s = 64;
            for (int i = 0; i < bgra.Length; i += 4) {
                bgra[i+3] = tx[s]; bgra[i+2] = tx[s+1]; bgra[i+1] = tx[s+2]; bgra[i] = tx[s+3]; s += 4;
            }
        } else if (fmt == 0x11221016u || fmt == 0x1122101Au) {
            int bxC = (W + 3) / 4, byC = (H + 3) / 4, pos = 64;
            bool is5 = (fmt == 0x1122101Au);
            int[] aPal = new int[8]; int[,] cPal = new int[4, 4];
            for (int by = 0; by < byC; by++) for (int bx = 0; bx < bxC; bx++) {
                byte[] blk = new byte[is5 ? 16 : 8];
                for (int w = 0; w < blk.Length; w += 2) { blk[w] = tx[pos+w+1]; blk[w+1] = tx[pos+w]; }
                pos += blk.Length;
                int cOff = is5 ? 8 : 0;
                ulong aBits = 0;
                if (is5) {
                    aPal[0] = blk[0]; aPal[1] = blk[1];
                    if (aPal[0] > aPal[1]) { for (int k = 1; k <= 6; k++) aPal[k+1] = ((7-k)*aPal[0] + k*aPal[1]) / 7; }
                    else { for (int k = 1; k <= 4; k++) aPal[k+1] = ((5-k)*aPal[0] + k*aPal[1]) / 5; aPal[6] = 0; aPal[7] = 255; }
                    aBits = (ulong)blk[2] | ((ulong)blk[3]<<8) | ((ulong)blk[4]<<16) | ((ulong)blk[5]<<24) | ((ulong)blk[6]<<32) | ((ulong)blk[7]<<40);
                }
                ushort c0 = (ushort)(blk[cOff] | (blk[cOff+1]<<8)), c1 = (ushort)(blk[cOff+2] | (blk[cOff+3]<<8));
                uint cBits = (uint)(blk[cOff+4] | (blk[cOff+5]<<8) | (blk[cOff+6]<<16) | (blk[cOff+7]<<24));
                cPal[0,0] = ((c0>>11)&31)*255/31; cPal[0,1] = ((c0>>5)&63)*255/63; cPal[0,2] = (c0&31)*255/31; cPal[0,3] = 255;
                cPal[1,0] = ((c1>>11)&31)*255/31; cPal[1,1] = ((c1>>5)&63)*255/63; cPal[1,2] = (c1&31)*255/31; cPal[1,3] = 255;
                if (!is5 && c0 <= c1) {
                    for (int ch = 0; ch < 3; ch++) cPal[2,ch] = (cPal[0,ch]+cPal[1,ch])/2;
                    cPal[2,3] = 255; cPal[3,0] = 0; cPal[3,1] = 0; cPal[3,2] = 0; cPal[3,3] = 0;
                } else {
                    for (int ch = 0; ch < 3; ch++) { cPal[2,ch] = (2*cPal[0,ch]+cPal[1,ch])/3; cPal[3,ch] = (cPal[0,ch]+2*cPal[1,ch])/3; }
                    cPal[2,3] = 255; cPal[3,3] = 255;
                }
                for (int py = 0; py < 4; py++) {
                    int y = by*4+py; if (y >= H) continue;
                    for (int px = 0; px < 4; px++) {
                        int x = bx*4+px; if (x >= W) continue;
                        int pi = py*4+px, ci = (int)((cBits>>(2*pi))&3);
                        int a = is5 ? aPal[(int)((aBits>>(3*pi))&7)] : cPal[ci,3];
                        int dst = (y*W+x)*4;
                        bgra[dst]=(byte)cPal[ci,2]; bgra[dst+1]=(byte)cPal[ci,1]; bgra[dst+2]=(byte)cPal[ci,0]; bgra[dst+3]=(byte)a;
                    }
                }
            }
        } else throw new Exception("Unsupported TXDT format 0x" + fmt.ToString("X8") + " in " + binPath);

        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }

    public static void RgbToHsv(byte r, byte g, byte b, out float h, out float s, out float v) {
        float rf = r/255f, gf = g/255f, bf = b/255f;
        float max = Math.Max(rf, Math.Max(gf, bf)), min = Math.Min(rf, Math.Min(gf, bf)), d = max - min;
        v = max; s = max > 0f ? d / max : 0f;
        if (d == 0f) h = 0f;
        else if (max == rf) h = 60f * (((gf - bf) / d) % 6f);
        else if (max == gf) h = 60f * (((bf - rf) / d) + 2f);
        else h = 60f * (((rf - gf) / d) + 4f);
        if (h < 0f) h += 360f;
    }

    public static void HsvToRgb(float h, float s, float v, out byte r, out byte g, out byte b) {
        float c = v * s;
        float x = c * (1f - Math.Abs(((h / 60f) % 2f) - 1f));
        float m = v - c;
        float rf=0, gf=0, bf=0;
        if (h < 60f)      { rf=c; gf=x; bf=0; }
        else if (h < 120f){ rf=x; gf=c; bf=0; }
        else if (h < 180f){ rf=0; gf=c; bf=x; }
        else if (h < 240f){ rf=0; gf=x; bf=c; }
        else if (h < 300f){ rf=x; gf=0; bf=c; }
        else              { rf=c; gf=0; bf=x; }
        r = Clamp((rf + m) * 255f); g = Clamp((gf + m) * 255f); b = Clamp((bf + m) * 255f);
    }

    public static void DrawImageFit(Graphics g, string pngPath, float x, float y, float w, float h, float opacity) {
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
}
"@
}

function Get-ModThemeConfig {
    param(
        [string]$ModRoot = '',
        [string]$PresetOverride = ''
    )
    if (-not $ModRoot) { $ModRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
    $cfgPath = Join-Path $ModRoot 'assets\theme_config.json'
    if (-not (Test-Path -LiteralPath $cfgPath)) {
        throw "theme_config.json tidak ditemukan: $cfgPath"
    }
    $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $activePreset = if ($PresetOverride) { $PresetOverride } elseif ($env:PES2017_THEME_PRESET) { $env:PES2017_THEME_PRESET } else { $cfg.preset }
    if ($activePreset) {
        if ($cfg.presets.PSObject.Properties.Name -contains $activePreset) {
            $p = $cfg.presets.$activePreset
            foreach ($prop in $p.PSObject.Properties) {
                $cfg.colors.($prop.Name) = $prop.Value
            }
        }
        $cfg.preset = $activePreset
    }
    return $cfg
}
