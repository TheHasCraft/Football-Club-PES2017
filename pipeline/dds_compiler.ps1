<#
  PES 2017 - Universal DDS Compiler (RAW & WESYS-wrapped, RGBA32 / DXT1 / DXT3 / DXT5 + Exact Mipmaps)
  Dot-source this file to get [Pes2017DdsCompiler]::CompileFromOriginal($origDds, $pngPath, $outDds)
  and [Pes2017DdsCompiler]::DecodeDdsToBitmap($ddsPath).
  Guarantees 100% header/format/mipmap/WESYS parity with vanilla PES 2017 DDS files.
#>
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression

if (-not ([System.Management.Automation.PSTypeName]'Pes2017DdsCompiler').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class Pes2017DdsCompiler {
    static uint U32LE(byte[] b, int o) { return (uint)b[o]|((uint)b[o+1]<<8)|((uint)b[o+2]<<16)|((uint)b[o+3]<<24); }
    static void W32LE(byte[] b, int o, uint v) { b[o]=(byte)v; b[o+1]=(byte)(v>>8); b[o+2]=(byte)(v>>16); b[o+3]=(byte)(v>>24); }

    static bool IsWesys(byte[] pk) {
        return pk.Length >= 16 && pk[3]=='W' && pk[4]=='E' && pk[5]=='S' && pk[6]=='Y' && pk[7]=='S';
    }

    static byte[] ZlibInflate(byte[] src, int off, int len) {
        using (var ms = new MemoryStream(src, off + 2, len - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var o = new MemoryStream()) { ds.CopyTo(o); return o.ToArray(); }
    }

    static uint Adler32(byte[] data) {
        uint a = 1, b = 0;
        for (int i = 0; i < data.Length; i++) {
            a = (a + data[i]) % 65521u;
            b = (b + a) % 65521u;
        }
        return (b << 16) | a;
    }

    static byte[] PackWesys(byte[] raw, byte b0, byte b1, byte b2) {
        byte[] deflated;
        using (var ms = new MemoryStream()) {
            using (var ds = new DeflateStream(ms, CompressionLevel.Optimal, true)) {
                ds.Write(raw, 0, raw.Length);
            }
            deflated = ms.ToArray();
        }
        uint adler = Adler32(raw);
        int compLen = 2 + deflated.Length + 4;
        byte[] outBuf = new byte[16 + compLen];
        outBuf[0] = b0; outBuf[1] = b1; outBuf[2] = b2;
        outBuf[3] = (byte)'W'; outBuf[4] = (byte)'E'; outBuf[5] = (byte)'S'; outBuf[6] = (byte)'Y'; outBuf[7] = (byte)'S';
        W32LE(outBuf, 8, (uint)compLen);
        W32LE(outBuf, 12, (uint)raw.Length);
        outBuf[16] = 0x78; outBuf[17] = 0x9C;
        Buffer.BlockCopy(deflated, 0, outBuf, 18, deflated.Length);
        int ap = 18 + deflated.Length;
        outBuf[ap]   = (byte)(adler >> 24);
        outBuf[ap+1] = (byte)(adler >> 16);
        outBuf[ap+2] = (byte)(adler >> 8);
        outBuf[ap+3] = (byte)(adler & 0xFF);
        return outBuf;
    }

    static ushort PackRgb565(int r, int g, int b) {
        return (ushort)(((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
    }

    static byte[] ExtractBgra(Bitmap bmp) {
        int W = bmp.Width, H = bmp.Height;
        byte[] bgra = new byte[W * H * 4];
        using (var copy = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(copy)) {
                g.CompositingMode = CompositingMode.SourceCopy;
                g.DrawImage(bmp, 0, 0, W, H);
            }
            var bd = copy.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(bd.Scan0, bgra, 0, bgra.Length);
            copy.UnlockBits(bd);
        }
        return bgra;
    }

    // Premultiplied-alpha safe resize (eliminates dark edge halo fringing on transparent mipmaps!)
    static Bitmap ResizeBitmap(Bitmap src, int nw, int nh) {
        int sw = src.Width, sh = src.Height;
        byte[] sPx = ExtractBgra(src);
        bool hasTrans = false;
        for (int i = 3; i < sPx.Length; i += 4) if (sPx[i] < 255) { hasTrans = true; break; }

        using (var workSrc = new Bitmap(sw, sh, hasTrans ? PixelFormat.Format32bppPArgb : PixelFormat.Format32bppArgb)) {
            if (hasTrans) {
                for (int i = 0; i < sPx.Length; i += 4) {
                    int a = sPx[i + 3];
                    sPx[i]     = (byte)((sPx[i]     * a + 127) / 255);
                    sPx[i + 1] = (byte)((sPx[i + 1] * a + 127) / 255);
                    sPx[i + 2] = (byte)((sPx[i + 2] * a + 127) / 255);
                }
            }
            var sbd = workSrc.LockBits(new Rectangle(0, 0, sw, sh), ImageLockMode.WriteOnly, workSrc.PixelFormat);
            Marshal.Copy(sPx, 0, sbd.Scan0, sPx.Length);
            workSrc.UnlockBits(sbd);

            using (var tmpDst = new Bitmap(nw, nh, workSrc.PixelFormat)) {
                using (var g = Graphics.FromImage(tmpDst)) {
                    g.CompositingMode = CompositingMode.SourceCopy;
                    g.CompositingQuality = CompositingQuality.HighQuality;
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    g.DrawImage(workSrc, 0, 0, nw, nh);
                }
                byte[] dPx = new byte[nw * nh * 4];
                var dbd = tmpDst.LockBits(new Rectangle(0, 0, nw, nh), ImageLockMode.ReadOnly, tmpDst.PixelFormat);
                Marshal.Copy(dbd.Scan0, dPx, 0, dPx.Length);
                tmpDst.UnlockBits(dbd);

                if (hasTrans) {
                    for (int i = 0; i < dPx.Length; i += 4) {
                        int a = dPx[i + 3];
                        if (a > 0 && a < 255) {
                            dPx[i]     = (byte)Math.Min(255, (dPx[i]     * 255 + a / 2) / a);
                            dPx[i + 1] = (byte)Math.Min(255, (dPx[i + 1] * 255 + a / 2) / a);
                            dPx[i + 2] = (byte)Math.Min(255, (dPx[i + 2] * 255 + a / 2) / a);
                        }
                    }
                }
                Bitmap dst = new Bitmap(nw, nh, PixelFormat.Format32bppArgb);
                var fbd = dst.LockBits(new Rectangle(0, 0, nw, nh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(dPx, 0, fbd.Scan0, dPx.Length);
                dst.UnlockBits(fbd);
                return dst;
            }
        }
    }

    // Standard PC Little-Endian BC1/DXT1 block encoder WITH 1-bit punch-through alpha support!
    static byte[] EncodeDxt1Level(byte[] bgra, int W, int H) {
        int bxC = Math.Max(1, (W + 3) / 4), byC = Math.Max(1, (H + 3) / 4);
        byte[] dst = new byte[bxC * byC * 8];
        int outPos = 0;
        int[] br = new int[16], bg = new int[16], bb = new int[16], ba = new int[16];
        int[,] pal = new int[4, 3];

        for (int by = 0; by < byC; by++) {
            for (int bx = 0; bx < bxC; bx++) {
                int minR = 255, minG = 255, minB = 255, maxR = 0, maxG = 0, maxB = 0, k = 0;
                bool hasPunchAlpha = false;
                int visCount = 0;
                for (int py = 0; py < 4; py++) {
                    int y = Math.Min(H - 1, by * 4 + py);
                    for (int px = 0; px < 4; px++) {
                        int x = Math.Min(W - 1, bx * 4 + px);
                        int off = (y * W + x) * 4;
                        int b = bgra[off], g = bgra[off+1], r = bgra[off+2], a = bgra[off+3];
                        br[k] = r; bg[k] = g; bb[k] = b; ba[k] = a; k++;
                        if (a < 128) { hasPunchAlpha = true; continue; }
                        visCount++;
                        if (r < minR) minR = r; if (r > maxR) maxR = r;
                        if (g < minG) minG = g; if (g > maxG) maxG = g;
                        if (b < minB) minB = b; if (b > maxB) maxB = b;
                    }
                }
                ushort c0 = 0, c1 = 0;
                uint bits = 0;
                if (hasPunchAlpha) {
                    if (visCount == 0) {
                        c0 = 0; c1 = 0; bits = 0xFFFFFFFFu;
                    } else {
                        c0 = PackRgb565(minR, minG, minB);
                        c1 = PackRgb565(maxR, maxG, maxB);
                        if (c0 > c1) { ushort t = c0; c0 = c1; c1 = t; }
                        pal[0,0] = ((c0>>11)&31)*255/31; pal[0,1] = ((c0>>5)&63)*255/63; pal[0,2] = (c0&31)*255/31;
                        pal[1,0] = ((c1>>11)&31)*255/31; pal[1,1] = ((c1>>5)&63)*255/63; pal[1,2] = (c1&31)*255/31;
                        for (int ch = 0; ch < 3; ch++) pal[2,ch] = (pal[0,ch] + pal[1,ch]) / 2;
                        for (int i = 0; i < 16; i++) {
                            if (ba[i] < 128) { bits |= (3u << (2 * i)); continue; }
                            int bestIdx = 0, bestErr = int.MaxValue;
                            for (int p = 0; p < 3; p++) {
                                int dr = br[i] - pal[p,0], dg = bg[i] - pal[p,1], db = bb[i] - pal[p,2];
                                int err = 2*dr*dr + 4*dg*dg + db*db;
                                if (err < bestErr) { bestErr = err; bestIdx = p; }
                            }
                            bits |= ((uint)bestIdx << (2 * i));
                        }
                    }
                } else {
                    int insR = (maxR - minR) >> 4, insG = (maxG - minG) >> 4, insB = (maxB - minB) >> 4;
                    minR = Math.Min(255, minR + insR); maxR = Math.Max(0, maxR - insR);
                    minG = Math.Min(255, minG + insG); maxG = Math.Max(0, maxG - insG);
                    minB = Math.Min(255, minB + insB); maxB = Math.Max(0, maxB - insB);
                    c0 = PackRgb565(maxR, maxG, maxB);
                    c1 = PackRgb565(minR, minG, minB);
                    if (c0 != c1) {
                        if (c0 < c1) { ushort t = c0; c0 = c1; c1 = t; }
                        pal[0,0] = ((c0>>11)&31)*255/31; pal[0,1] = ((c0>>5)&63)*255/63; pal[0,2] = (c0&31)*255/31;
                        pal[1,0] = ((c1>>11)&31)*255/31; pal[1,1] = ((c1>>5)&63)*255/63; pal[1,2] = (c1&31)*255/31;
                        for (int ch = 0; ch < 3; ch++) {
                            pal[2,ch] = (2*pal[0,ch] + pal[1,ch]) / 3;
                            pal[3,ch] = (pal[0,ch] + 2*pal[1,ch]) / 3;
                        }
                        for (int i = 0; i < 16; i++) {
                            int bestIdx = 0, bestErr = int.MaxValue;
                            for (int p = 0; p < 4; p++) {
                                int dr = br[i] - pal[p,0], dg = bg[i] - pal[p,1], db = bb[i] - pal[p,2];
                                int err = 2*dr*dr + 4*dg*dg + db*db;
                                if (err < bestErr) { bestErr = err; bestIdx = p; }
                            }
                            bits |= ((uint)bestIdx << (2 * i));
                        }
                    }
                }
                dst[outPos]   = (byte)(c0 & 0xFF);
                dst[outPos+1] = (byte)(c0 >> 8);
                dst[outPos+2] = (byte)(c1 & 0xFF);
                dst[outPos+3] = (byte)(c1 >> 8);
                dst[outPos+4] = (byte)(bits & 0xFF);
                dst[outPos+5] = (byte)((bits >> 8) & 0xFF);
                dst[outPos+6] = (byte)((bits >> 16) & 0xFF);
                dst[outPos+7] = (byte)((bits >> 24) & 0xFF);
                outPos += 8;
            }
        }
        return dst;
    }

    // Standard PC Little-Endian BC2/DXT3 or BC3/DXT5 block encoder
    static byte[] EncodeDxt35Level(byte[] bgra, int W, int H, bool isDxt5) {
        int bxC = Math.Max(1, (W + 3) / 4), byC = Math.Max(1, (H + 3) / 4);
        byte[] dst = new byte[bxC * byC * 16];
        int outPos = 0;
        int[] br = new int[16], bg = new int[16], bb = new int[16], ba = new int[16];
        int[] aPal = new int[8];
        int[,] cPal = new int[4, 3];

        for (int by = 0; by < byC; by++) {
            for (int bx = 0; bx < bxC; bx++) {
                int minA = 255, maxA = 0, minR = 255, minG = 255, minB = 255, maxR = 0, maxG = 0, maxB = 0, vis = 0, k = 0;
                for (int py = 0; py < 4; py++) {
                    int y = Math.Min(H - 1, by * 4 + py);
                    for (int px = 0; px < 4; px++) {
                        int x = Math.Min(W - 1, bx * 4 + px);
                        int off = (y * W + x) * 4;
                        int b = bgra[off], g = bgra[off+1], r = bgra[off+2], a = bgra[off+3];
                        br[k] = r; bg[k] = g; bb[k] = b; ba[k] = a; k++;
                        if (a < minA) minA = a; if (a > maxA) maxA = a;
                        if (a > 0) {
                            vis++;
                            if (r < minR) minR = r; if (r > maxR) maxR = r;
                            if (g < minG) minG = g; if (g > maxG) maxG = g;
                            if (b < minB) minB = b; if (b > maxB) maxB = b;
                        }
                    }
                }
                if (isDxt5) {
                    ulong aBits = 0;
                    if (maxA == minA) { dst[outPos] = (byte)maxA; dst[outPos+1] = (byte)maxA; }
                    else {
                        aPal[0] = maxA; aPal[1] = minA;
                        for (int s = 1; s <= 6; s++) aPal[s+1] = ((7-s)*maxA + s*minA) / 7;
                        for (int i = 0; i < 16; i++) {
                            int bestAi = 0, bestErr = int.MaxValue;
                            for (int p = 0; p < 8; p++) { int e = Math.Abs(ba[i]-aPal[p]); if (e < bestErr) { bestErr = e; bestAi = p; } }
                            aBits |= ((ulong)bestAi << (3 * i));
                        }
                        dst[outPos] = (byte)maxA; dst[outPos+1] = (byte)minA;
                    }
                    dst[outPos+2] = (byte)(aBits & 0xFF);
                    dst[outPos+3] = (byte)((aBits >> 8) & 0xFF);
                    dst[outPos+4] = (byte)((aBits >> 16) & 0xFF);
                    dst[outPos+5] = (byte)((aBits >> 24) & 0xFF);
                    dst[outPos+6] = (byte)((aBits >> 32) & 0xFF);
                    dst[outPos+7] = (byte)((aBits >> 40) & 0xFF);
                } else {
                    for (int i = 0; i < 16; i += 2) {
                        int n0 = (ba[i] * 15 + 127) / 255;
                        int n1 = (ba[i+1] * 15 + 127) / 255;
                        dst[outPos + i/2] = (byte)((n0 & 0xF) | ((n1 & 0xF) << 4));
                    }
                }

                ushort c0 = 0, c1 = 0; uint cBits = 0;
                if (vis > 0) {
                    int insR = (maxR - minR) >> 4, insG = (maxG - minG) >> 4, insB = (maxB - minB) >> 4;
                    minR = Math.Min(255, minR + insR); maxR = Math.Max(0, maxR - insR);
                    minG = Math.Min(255, minG + insG); maxG = Math.Max(0, maxG - insG);
                    minB = Math.Min(255, minB + insB); maxB = Math.Max(0, maxB - insB);
                    c0 = PackRgb565(maxR, maxG, maxB); c1 = PackRgb565(minR, minG, minB);
                    if (c0 != c1) {
                        if (c0 < c1) { ushort t = c0; c0 = c1; c1 = t; }
                        cPal[0,0] = ((c0>>11)&31)*255/31; cPal[0,1] = ((c0>>5)&63)*255/63; cPal[0,2] = (c0&31)*255/31;
                        cPal[1,0] = ((c1>>11)&31)*255/31; cPal[1,1] = ((c1>>5)&63)*255/63; cPal[1,2] = (c1&31)*255/31;
                        for (int ch = 0; ch < 3; ch++) {
                            cPal[2,ch] = (2*cPal[0,ch] + cPal[1,ch]) / 3;
                            cPal[3,ch] = (cPal[0,ch] + 2*cPal[1,ch]) / 3;
                        }
                        for (int i = 0; i < 16; i++) {
                            if (ba[i] == 0) continue;
                            int bestCi = 0, bestErr = int.MaxValue;
                            for (int p = 0; p < 4; p++) {
                                int dr = br[i]-cPal[p,0], dg = bg[i]-cPal[p,1], db = bb[i]-cPal[p,2];
                                int e = 2*dr*dr + 4*dg*dg + db*db;
                                if (e < bestErr) { bestErr = e; bestCi = p; }
                            }
                            cBits |= ((uint)bestCi << (2 * i));
                        }
                    }
                }
                dst[outPos+8]  = (byte)(c0 & 0xFF);
                dst[outPos+9]  = (byte)(c0 >> 8);
                dst[outPos+10] = (byte)(c1 & 0xFF);
                dst[outPos+11] = (byte)(c1 >> 8);
                dst[outPos+12] = (byte)(cBits & 0xFF);
                dst[outPos+13] = (byte)((cBits >> 8) & 0xFF);
                dst[outPos+14] = (byte)((cBits >> 16) & 0xFF);
                dst[outPos+15] = (byte)((cBits >> 24) & 0xFF);
                outPos += 16;
            }
        }
        return dst;
    }

    public static void CompileFromOriginal(string origDdsPath, string pngPath, string outDdsPath) {
        byte[] origPacked = File.ReadAllBytes(origDdsPath);
        bool wesys = IsWesys(origPacked);
        byte[] origRaw = wesys ? ZlibInflate(origPacked, 16, (int)U32LE(origPacked, 8)) : origPacked;
        if (origRaw.Length < 128 || origRaw[0]!='D' || origRaw[1]!='D' || origRaw[2]!='S' || origRaw[3]!=' ')
            throw new Exception("Not a valid DDS: " + origDdsPath);

        int H = (int)U32LE(origRaw, 12), W = (int)U32LE(origRaw, 16);
        int mipCount = (int)U32LE(origRaw, 28);
        int levels = Math.Max(1, mipCount);
        uint pfFlags = U32LE(origRaw, 80);
        string fc = System.Text.Encoding.ASCII.GetString(origRaw, 84, 4).TrimEnd('\0');
        uint aMask = U32LE(origRaw, 104);

        using (var srcBmp = new Bitmap(pngPath)) {
            Bitmap work = (srcBmp.Width == W && srcBmp.Height == H) ? (Bitmap)srcBmp.Clone() : ResizeBitmap(srcBmp, W, H);
            try {
                using (var ms = new MemoryStream(origRaw.Length)) {
                    // Copy exact 128-byte vanilla DDS header verbatim!
                    ms.Write(origRaw, 0, 128);
                    int lw = W, lh = H;
                    for (int m = 0; m < levels; m++) {
                        Bitmap lvlBmp = (m == 0) ? work : ResizeBitmap(work, lw, lh);
                        try {
                            byte[] bgra = ExtractBgra(lvlBmp);
                            byte[] enc;
                            if ((pfFlags & 4) != 0) {
                                if (fc == "DXT1") enc = EncodeDxt1Level(bgra, lw, lh);
                                else if (fc == "DXT5") enc = EncodeDxt35Level(bgra, lw, lh, true);
                                else if (fc == "DXT3") enc = EncodeDxt35Level(bgra, lw, lh, false);
                                else throw new Exception("Unsupported DDS FourCC: " + fc);
                            } else {
                                // Uncompressed 32-bit BGRA (r=0x00ff0000, g=0x0000ff00, b=0x000000ff, a=0xff000000 or 0)
                                uint bitCount = U32LE(origRaw, 88);
                                if (bitCount != 32) throw new Exception("Unsupported uncompressed DDS RGBBitCount=" + bitCount + " in " + origDdsPath);
                                enc = new byte[bgra.Length];
                                Buffer.BlockCopy(bgra, 0, enc, 0, bgra.Length);
                                if (aMask == 0) {
                                    for (int i = 3; i < enc.Length; i += 4) enc[i] = 255;
                                }
                            }
                            ms.Write(enc, 0, enc.Length);
                        } finally {
                            if (m > 0) lvlBmp.Dispose();
                        }
                        lw = Math.Max(1, lw / 2);
                        lh = Math.Max(1, lh / 2);
                    }
                    byte[] newRaw = ms.ToArray();
                    if (newRaw.Length != origRaw.Length) {
                        throw new Exception("DDS byte-size mismatch for " + Path.GetFileName(origDdsPath) + ": got " + newRaw.Length + ", expected " + origRaw.Length);
                    }
                    byte[] outBytes = wesys ? PackWesys(newRaw, origPacked[0], origPacked[1], origPacked[2]) : newRaw;
                    if (wesys) {
                        byte[] verify = ZlibInflate(outBytes, 16, (int)U32LE(outBytes, 8));
                        if (verify.Length != newRaw.Length) throw new Exception("WESYS round-trip verify failed!");
                    }
                    Directory.CreateDirectory(Path.GetDirectoryName(outDdsPath));
                    File.WriteAllBytes(outDdsPath, outBytes);
                }
            } finally {
                work.Dispose();
            }
        }
    }

    public static Bitmap DecodeDdsToBitmap(string ddsPath) {
        byte[] pk = File.ReadAllBytes(ddsPath);
        byte[] raw = IsWesys(pk) ? ZlibInflate(pk, 16, (int)U32LE(pk, 8)) : pk;
        int H = (int)U32LE(raw, 12), W = (int)U32LE(raw, 16);
        uint pfFlags = U32LE(raw, 80);
        string fc = System.Text.Encoding.ASCII.GetString(raw, 84, 4).TrimEnd('\0');
        byte[] bgra = new byte[W * H * 4];
        if ((pfFlags & 4) != 0) {
            bool is5 = (fc == "DXT5"), is3 = (fc == "DXT3");
            int bsz = (is5 || is3) ? 16 : 8;
            int bxC = Math.Max(1, (W + 3) / 4), byC = Math.Max(1, (H + 3) / 4), pos = 128;
            int[] aPal = new int[8]; int[,] cp = new int[4, 4];
            for (int by = 0; by < byC; by++) for (int bx = 0; bx < bxC; bx++) {
                int cOff = (is5 || is3) ? pos + 8 : pos;
                ulong aBits = 0;
                if (is5) {
                    aPal[0] = raw[pos]; aPal[1] = raw[pos+1];
                    if (aPal[0] > aPal[1]) { for (int k = 1; k <= 6; k++) aPal[k+1] = ((7-k)*aPal[0]+k*aPal[1])/7; }
                    else { for (int k = 1; k <= 4; k++) aPal[k+1] = ((5-k)*aPal[0]+k*aPal[1])/5; aPal[6]=0; aPal[7]=255; }
                    aBits = (ulong)raw[pos+2]|((ulong)raw[pos+3]<<8)|((ulong)raw[pos+4]<<16)|((ulong)raw[pos+5]<<24)|((ulong)raw[pos+6]<<32)|((ulong)raw[pos+7]<<40);
                }
                ushort c0 = (ushort)(raw[cOff]|(raw[cOff+1]<<8)), c1 = (ushort)(raw[cOff+2]|(raw[cOff+3]<<8));
                uint cb = (uint)(raw[cOff+4]|(raw[cOff+5]<<8)|(raw[cOff+6]<<16)|(raw[cOff+7]<<24));
                cp[0,0]=((c0>>11)&31)*255/31; cp[0,1]=((c0>>5)&63)*255/63; cp[0,2]=(c0&31)*255/31; cp[0,3]=255;
                cp[1,0]=((c1>>11)&31)*255/31; cp[1,1]=((c1>>5)&63)*255/63; cp[1,2]=(c1&31)*255/31; cp[1,3]=255;
                if (!is5 && !is3 && c0 <= c1) {
                    for (int ch=0;ch<3;ch++) cp[2,ch]=(cp[0,ch]+cp[1,ch])/2;
                    cp[2,3]=255; cp[3,0]=0; cp[3,1]=0; cp[3,2]=0; cp[3,3]=0;
                } else {
                    for (int ch=0;ch<3;ch++){ cp[2,ch]=(2*cp[0,ch]+cp[1,ch])/3; cp[3,ch]=(cp[0,ch]+2*cp[1,ch])/3; }
                    cp[2,3]=255; cp[3,3]=255;
                }
                for (int py=0;py<4;py++){
                    int y=by*4+py; if(y>=H) continue;
                    for (int px=0;px<4;px++){
                        int x=bx*4+px; if(x>=W) continue;
                        int pi=py*4+px, ci=(int)((cb>>(2*pi))&3);
                        int a = is5 ? aPal[(int)((aBits>>(3*pi))&7)] : is3 ? (((pi%2==0)?(raw[pos+pi/2]&0xF):((raw[pos+pi/2]>>4)&0xF))*17) : cp[ci,3];
                        int d=(y*W+x)*4;
                        bgra[d]=(byte)cp[ci,2]; bgra[d+1]=(byte)cp[ci,1]; bgra[d+2]=(byte)cp[ci,0]; bgra[d+3]=(byte)a;
                    }
                }
                pos += bsz;
            }
        } else {
            uint aMask = U32LE(raw, 104);
            int s = 128;
            for (int i = 0; i < bgra.Length; i += 4) {
                bgra[i]=raw[s]; bgra[i+1]=raw[s+1]; bgra[i+2]=raw[s+2]; bgra[i+3]=(aMask!=0)?raw[s+3]:(byte)255; s+=4;
            }
        }
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        var bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }
}
"@
}
